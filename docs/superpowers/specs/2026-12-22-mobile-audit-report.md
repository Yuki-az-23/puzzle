# Phone audit of Equilibrium 0.42.0: report

Begun 2026-12-22, finished 2026-12-25. The rules that came out of it are in `2026-12-22-mobile-audit-design.md` and in section 15.42 of the main spec. This report says what was wrong, what is changed, how it was checked, and what is still open.

The request, in short: check all design, UI, effects and interactions on mobile, in every stage and state; make it run better; check with the onboarding coach that the game teaches one thing after another; all hints and tutorials look broken on a phone; some buttons are so small that nobody understands them; everything should be responsive.

## 1. In short

You were right on every point. The worst findings were these:

- **Taps were stolen.** Two round buttons (Turn, Remove) stood on the cells beside a piece and caught the taps meant for those cells. Level 18's best line could not be played with a finger, and twelve levels between 33 and 58 were lost for a similar reason.
- **Hints and tutorials were broken on a phone.** A hint had no words, its box covered the board, and the line above the board still said the old thing. The tutorial drew its picture as small as 16 points a cell and laid white frames across its own buttons.
- **Controls were hidden.** With the phone held sideways, the pieces you place stood under the fold of a scrolling column on 21 levels.
- **The board said things that were not true.** A full green ring stood round an Observer at 2 of 43, the same as at 3 of 3.
- **The game taught too much at once** on some levels, and used words nobody had explained ("density", "stock", "cluster").
- **It was heavy.** The first tap on Play stopped the picture for almost a second on a fast computer, and the download was 15 MB.

All of this is changed and tested on every one of the 64 levels. The repaired game has the number 0.43.0; you gave the word to publish it on 25 December 2026. Only the game and the website change; the server stays as it is.

Three old files went away with the things they belonged to, each with its `.uid` file: `src/ui/context_buttons.gd` (the two round buttons) and the tests `test_context_buttons.gd` and `test_hint_chip_place.gd` (the round buttons, the hint's box on the board). Git keeps them.

## 2. How it was checked

- The real web version in Chrome, set up as a phone, at 13 phone sizes: upright from 320x460 to 412x795, sideways from 568x270 to 870x350.
- 1,492 pictures of the old version: every state of every level (tutorial steps, cue, demonstration, three hint presses, ready, pulse), the menus, results and effects. Ten viewers looked at all of them without knowing the code, and three sceptics tried to refute each finding. 201 faults stood, 18 fell.
- All 64 stored solutions played with real finger taps, slow and fast, and random fingers.
- Every level measured at 11 sizes: which button is cut or off the screen, how small the smallest cell is.
- A finger that taps twice, on every button that changes the screen.
- The page before the game (the landing page) and the loading screen, upright and sideways: they fit, nothing to repair.
- The learning ladder with the onboarding coach: section 4.

After the repairs everything was checked again by new eyes:

- **Pictures.** 1,434 new pictures of every level, state, menu and result. Of the 201 faults 188 were gone, 12 were better and one was still there. The viewers reported 109 new things. The sceptics confirmed 45 (6 larger, 39 small) and refuted the rest. The 45 are repaired, but for three: the cells of the largest boards sideways (two reports, they need new boards) and the wording of the play data question, which is yours.
- **Code.** A first review of all changes found 33 real faults, a second one 25. All are repaired. The worst of them:
  - A finger that rested on Skip while the wave ended sent the next wave with the old board. On 82 of 102 boards of levels 11 to 64 the try was then surely lost.
  - At text size 2.0 the list of levels had no height at all on two small phones, and the title's footer lay over Play, Levels or Settings.
  - A touch that stopped the gliding list of levels opened a level.
  - Notes of "What happened" blamed the player for things the best play does too.
- **Safari's engine.** It showed one more: the note "works better in Chrome" lay over Play on every phone held sideways. Now it stays away where there is no room.
- **The repairs themselves.** Three more sceptics tried to break the newest repairs, with real touches in Chrome and in Safari's engine. This was worth it, because two of the faults came from my own work:
  - My first repair of the scrolling lost taps: first those that shook a little, later those that wandered 9 points on a page that shows whole. Both are gone, and each has a test that failed first.
  - The browser tells the game about every movement of a finger twice, so a list ran twice as far as the finger. With a second finger on the screen it jumped by the distance between the two.
  - A touch that the phone takes away (a call, the swipe that leaves the browser) counted as a tap. A finger that came up over Pulse from the lower edge sent the wave. 0.42.0 did this too.
  - A double tap on a list in Settings chose a line of it, and a swipe over the lesson card went on to the next step. 0.42.0 did both.
- **The last repairs of the header, the hints and the marks on the board.** A sceptic tried to break each of the three. They found faults in each, all repaired:
  - On a small iPhone the header kept room for a word that is seldom there, and level 57's stars and score slid out of sight.
  - The cross of a lost stream could land on the gauge or under the white frame of the framed cell, and on level 35 one stream between two pieces had no cross at all.
  - A hint asked for a new piece while one stood idle on a wrong cell. On levels 1 to 10 that cost a star.
- **My own last look** found small things that had been there all along. The stars and the score stood about 30 points left of the level's name on every upright phone. A row of Settings grew by 4 points when a finger touched it, and all rows under it moved (0.42.0 did this too). At text size 2.0 the title's page ran 35 points for 10 points of finger. A long line under the wave banner shone through it.
- **New readers** looked at the hints and the lesson cards once more: section 4.
- **A third code review** (five reviewers, three sceptics) read those repairs: 13 different faults, all real, one larger and twelve small. All are repaired. The reviewers played about 55,000 random boards and 2,150 pulses for it.
- **A last round of pictures**, about 2,480 of the finished version. Of the 45 faults of the round before nearly all were gone. Three sceptics confirmed 22 new ones (3 larger, 19 small) and refuted 34. All but one are repaired; the one that is left is in section 8. The three larger ones were two mistakes:
  - A later wave opened with "Press Pulse to send this wave" over the board of the wave before. Every later wave needs a change, so doing what the line said lost the try (seen by finger on 43, 45, 47, 58 and 59).
  - An Observer with a red frame carries a note from the last try. A tap that wanted to read it sent the wave.
- **A fourth code review** (five reviewers, three sceptics) read everything that was changed after the third: 15 faults, all real, two larger and thirteen small, all repaired. The two larger ones were about the note on a framed Observer: with larger letters it lost its last sentence, "One more tap sends the wave", and a double tap on it did send the wave. The reviewers held about 260,000 layouts of levels 9 and 10 against the hint and pressed the bulb on 4,655 real boards.
- **Two small reviews** then read only the newest repairs, because each round had found something in them: 6 and 9 faults, all real, one of them larger. It was mine again: a repair for the keyboard made the second press of R turn another piece than the first. All are repaired.
- **The finger that plays all 64 levels** found one more. A quick "tile, cell, cell" (take a piece, place it, turn it) lost its third tap, and level 45 with it. My own guard against double taps had swallowed it.
- **The closing review** (two reviewers, two sceptics) read those last repairs: seven points, five of them right, all small. Two were faults, both for players with a keyboard: a click on a piece counted as if the arrow keys had gone there, and after one look at the score the wave number stayed cut off under every long line. Two were gaps in my tests, one was a wrong comment.
- **A last reviewer** read only the repairs of those five and found three more, all rare: they need a keyboard and a finger at the same time, or a very long line. They are repaired too. Then a program made 28,000 random steps (wheel, finger, keys, long and short lines) and compared the game with a second description of the rule: none went wrong. I also broke about twenty of these rules on purpose, one at a time, and the tests noticed each one.

## 3. What was wrong, and what it is now

| | Before | Now |
|---|---|---|
| **A. Fingers** | Round buttons lay on cells. A double tap on "Got it" sent an empty wave, on Skip it lost the try, on the title's flag it changed the language. After a placement a tap on the tile put the piece back. After taking a piece away the next tap did nothing. Sliding a piece from the tray did nothing. | No button lies on a cell. Take, place, take, place works. One tap too many is repaired by the next tap. A piece slides from the tray onto the board. A second finger, a small slip or a double tap does no harm. |
| **B. Phones with a pen** | A Galaxy Ultra got the computer layout with 29-point buttons and keyboard hints. | It is a phone. |
| **C. Tutorial card** | Cells of 16 to 24 points on 46 of 132 steps. Frames across the card's own buttons. A tick and a cross on one Observer. | Cells of at least 44 points upright and 36 sideways (less only on phones under 380x560). The card steps aside, so the control it speaks of is seen with its frame, and a tap on that control answers the card. One verdict per Observer. Sideways: picture left, words right. |
| **D. Hints** | No words; a box over the board; the line above said something else. | The line above the board says the hint in plain words: where, what, exactly. Small dots on the bulb count the presses. "This try cannot be won" says what to do and lights that button. |
| **E. Controls** | Pieces and Pulse under the fold sideways; the only line that says what to do was cut on 24 levels; icons without words. | Everything you press is whole, at least 44 points, and always on the screen, on every level, size, text size and language. Only information scrolls. A small word stands under each round icon where there is room. The help line is never cut. |
| **F. The board** | Green rings at 2 of 43, dim numbers, black pieces on black, a cross and a disc over each other, the pattern of a perfect wave over the next wave. | A full green ring means exactly the number. Numbers are strong. Pieces keep their colour. Each stream ends in one cross on a free place. The pattern lies under the pieces. |
| **G. Words** | "Kin armed, facing right", "row 1, column 3", "After up, a tap takes one away". "Press Pulse to send this wave" stood on the screen when sending it would end the try. A wave banner with "0:00 planning" over the new wave. Results full of tables. | The line says the next useful act, and offers the pulse only while it is not sure to end the try. Else it says what the wave still lacks: "Add a Kin [+], or move a piece. Like this, the Observer ends with 2 of 3 at best." When no wave can bring the number any more, it says so and lights Rewind or Restart. A refusal says what to do instead. The banner stands over the header, without times. Results of 1 to 10 show stars and pieces; from 11 the points add up line by line. "What happened" is one sentence per note. |
| **Notes from the last try** | Red frames nobody explained, and a tap that wanted to read one placed a piece. | One line says what they are. The first tap on a frame reads its note and says what the next tap will do. |
| **The gauge** | Too hot was red in the text and blue on the gauge; other names in the lesson. | One thermometer everywhere: cold and blue left, green zone in the middle, hot and red right. |
| **Menus** | A finger that started on a level card did not scroll the list. Level names cut. Settings sideways showed one row. | The list scrolls from anywhere. Names are whole; a locked level says "Win level 46 first". Settings sideways opens with three whole rows. |

The boards of 9x9 to 12x12 stay small on a phone held sideways (about 22 to 30 points a cell). Only new boards can change that: section 8.

## 4. The learning ladder

### The piece in plain words

A puzzle game for a phone. A stream of dots flies out of a start point. You put small pieces on a grid that turn, join, clean, copy or break the stream, so that a ring gets exactly the number it asks for. Later a level has several waves, a clock, several types of dots and a temperature gauge that must end in its middle zone.

### The newcomer

An adult who plays simple puzzle games on a phone for a few minutes at a time (matching games, pipe games, sudoku), with one hand and often without sound. They already know: tap and drag, a line that goes from a start to an end, levels with one to three stars, points, a hint lamp, a restart arrow, a countdown, colours that must match. They know none of this game's words.

### The functions

K = already known, C = converted (they do something similar elsewhere), N = new. *Slanted words* are the game's own words, with the plain meaning beside them.

| # | Function (one action, one visible result) | | Attaches to |
|---|---|---|---|
| 1 | Bring the *stream* (the moving dots) to the *Observer* (the ring with a number) | C | pipe games: join start and end |
| 2 | A stream flies straight until something turns it | C | a ball, a ray of light |
| 3 | A *Kin [+]* on the stream turns it | C | a corner piece of pipe |
| 4 | Tap an empty cell to put a piece there | K | |
| 5 | Tap the Observer to send the stream (one send is a *pulse*) | C | a "go" button |
| 6 | Tap a piece to turn it a quarter | K | pipe games |
| 7 | Keep tapping: after the fourth direction the piece is gone | C | a switch that runs through its settings |
| 8 | A *Barrier* (a blocked cell) stops a stream | K | a wall |
| 9 | The Observer wants exactly its number; one too many also fails | C | paying with exact change |
| 10 | A stream that is not needed may be left to miss | C | 9 |
| 11 | Two streams into one Observer add up | C | adding |
| 12 | The number on the tile is how many pieces you have | K | limited moves |
| 13 | Two Observers, each with its own number | C | two goals |
| 14 | Fewer pieces earn more stars ("used 2, best 2") | C | "par" in golf |
| 15 | A level can have several *waves* (sends) | C | rounds in a game |
| 16 | Each wave comes from another start | C | 15 |
| 17 | The Observer keeps its number from wave to wave | C | a piggy bank |
| 18 | The pieces stay as well; drag one to the new stream | C | moving a chess piece |
| 19 | Points earn the stars | K | matching games |
| 20 | A clock runs on each wave; at 0:00 it sends itself | K | a countdown |
| 21 | The *Pulse* button sends the wave as well | C | 5 |
| 22 | One Kin can turn two streams that cross in it | C | 3 |
| 23 | Streams that meet in a Kin leave as one bigger dot; the number on a dot is what it counts for | N | adding |
| 24 | A second *type* (shape and colour) | K | matching games |
| 25 | Each Observer takes only its own type | K | colour matching |
| 26 | One dot holds at most 9; the rest is lost | N | a full glass |
| 27 | *Rewind* takes back one wave | C | undo |
| 28 | A *Tide [-]* destroys 1s and 2s | N | a sieve |
| 29 | 3s and 4s come out of a Tide *Refined* (marked, worth more) | N | a sieve |
| 30 | Refined earns three times the points | C | a bonus |
| 31 | A gauge must end in its middle zone (*Equilibrium*) | C | a thermometer |
| 32 | Every dot heats it; too hot (*Overlord*) ends the try. A lost dot heats it most (37) | C | a thermometer |
| 33 | A Tide cools it | C | a thermometer |
| 34 | Kin, then Tide on the same dots is a *Perfect Loop* (a combo) | N | combos in matching games |
| 35 | A Tide halves 5 and up | C | cutting in half |
| 36 | Too cold (*Basis*) ends the try too | C | 32 |
| 37 | Ending near the zone's edge gives bonus points | C | a risk bonus |
| 38 | An *Echo [\*]* makes two dots out of one | N | a copier |
| 39 | Copies move two cells at a time | C | a fast lane |
| 40 | A Kin joins only what arrives at the same moment | C | 23 |
| 41 | An Echo splits a 9 into 3s | N | sharing a bar of chocolate |
| 42 | Echo, then Tide is a *Quantum Collapse* | C | 34 |
| 43 | A third type | K | 24 |
| 44 | A *Prism [/]* breaks a dot into 2s | N | breaking a bar of chocolate |
| 45 | Every second piece changes to the next type | N | dealing cards in turn |
| 46 | The types follow each other in a circle | N | the days of the week |
| 47 | Prism, Kin, Tide is a combo of three | C | 34 |
| 48 | An Observer that you skip in a wave asks for one more | N | a pet that gets hungrier |
| 49 | Feed it, and it asks for one less | C | 48 |
| 50 | A Prism only turns what is too small to break | C | 3 |
| 51 | All four pieces in a row are the *Full Spectrum* | C | 34 |
| 52 | One group of dots makes one combo, the longest | C | 34 |
| 53 | Each piece left in the tray earns 50 points | C | 19 |
| 54 | The diamond on the gauge shows where this pulse will end | C | a weather forecast |
| 55 | One Observer can take several types | C | 25; a joker card |
| 56 | Each dot on Rewind is one use; a dot comes back when you get further than before | C | lives in a game |

### The ladder

Every stair is one level that brings one function (two where the board of today needs both; those are marked, and they are the first work for the redesign of the waves). "Shown" is what the player sees before touching anything: the *cue* is the "New: ..." line above the board, the *picture* is the short moving tutorial, and in *Follow me* the board plays the moves and the player repeats them. A try costs nothing: nobody loses lives, and Restart is always there.

Levels 2 to 10 show the cue alone on a first visit. Their picture waits behind the Tutorial button, and Follow me comes after two misses. That is the owner's decision of 17 December, because Follow me would give away the best answer. So on these nine boards the sentence of the cue carries the lesson, and it must be plain.

| Level | Adds | Shown by | Done alone and repeated | Combined with | Test | Reward |
|---|---|---|---|---|---|---|
| 1 | 1 to 5: the goal and the first turn | picture: the stream flies past the Observer; a Kin turns it in; then Follow me | every board to 10 | | 2 | the ring fills and lights up; first win after two taps |
| 2 | 6 turning | cue "tap a Kin to turn it" | 3, 4, 5 | 3 | 3 | the stream goes where they point |
| 3 | 7 taking away | cue "keep tapping a Kin to remove it" | 4 to 9, whenever a piece is wrong | 6 | 5 | a mistake is undone with a tap |
| 4 | 8 Barrier | cue | 7, 9 | 6 | 9 | a way round it, found alone |
| 5 | 9, 10 exactly; one stream may miss | cue "exactly the number, no more" | 6, 8, 9 | | 9 | picking the right stream |
| 6 | 11 adding up | cue | 8, 9, 10 | 9 | 9 | two streams, one full ring |
| 7 | 12 the stock | cue "you have only two Kin" | 8, 9, 10 | 8 | 10 | a shorter way |
| 8 | 13 two Observers | cue | 9 | 9 | 9 | two rings light at once |
| 9 | nothing new (a bigger board) | cue | | 6 to 13 | the test of 1 to 13 | the whole toolbox works |
| 10 | 14 fewer pieces | cue "win with 2 Kin to get 3 stars"; the count of pieces is on the screen | 1 to 10 again, for stars | 3 | 10 | a third star for a smart idea; rest |
| 11 | 15 to 18 waves | cue; pictures: the next wave comes from elsewhere; the Kin moves over; Follow me | 12, 13 | 3 | 13 | the ring keeps its number |
| 12 | 19 points earn the stars | picture on the score, which appears here: "now your score earns the stars" | 13 to 64 | | 13 | a visible goal for the next star |
| 14 | 20, 21 the clock | picture on the Pulse button | 15 to 18 | 16 | 18 | no more waiting: send early |
| 15 | 53 each piece left over earns points | picture on the piece count, which comes back here: "each unused Kin earns 50 points" | 16 to 64 | 14, 19 | 18 | a saved piece pays; rest |
| 19 | 22 one Kin, two streams | picture: beside the crossing one is lost; on the crossing both arrive; Follow me | 21, 23 | 3 | 21 | one piece does two jobs |
| 20 | 23 leave as one | picture: 1 and 1 meet, one 2 leaves | 21, 22, 23 | 22 | 23 | a bigger dot |
| 24 | 24, 25 types | pictures: the new type; own type taken; other type lost; Follow me | 25 to 28 | 6, 16 | 28 | two colours home |
| 29 | 26 at most 9 | picture; Follow me | 30, 31 | 23 | 31 | nothing is lost |
| 30 | 27, 56 Rewind | picture on the button, which appears here: "each dot on Rewind takes back one wave" | 31 to 64 | 26 | 31 | one wave back, not the whole level |
| 32 | 28 to 30 Tide *(two halves)* | cue; pictures: the new piece, 1s and 2s go; 3s and 4s come out Refined and earn three times the points; Follow me | 33, 34 | 23 | 34 | the Refined mark |
| 33 | 30 again, on the score itself | picture on the score | 34 to 40 | 29 | 34 | three times the points |
| 35 | 31 to 33 the gauge | cue; four pictures: this gauge shows the heat; end in the middle to win; dots heat it, too hot ends the try; a Tide cools it; Follow me | 36, 37 | 26 | 37 | ending in the zone |
| 36 | 54 the diamond | picture on the gauge: "the diamond shows where this pulse ends" | 37 to 64 | 31 | 37 | no more guessing |
| 37 | the rest of 32: lost dots heat most | pictures: they miss, the gauge leaves the zone; a Tide takes them out first | 38 to 40 | 26 | 37 | a calm finish |
| 38 | 34, 35 Perfect Loop *(two halves)* | pictures; the goal "Needs: Perfect Loop"; Follow me | 39, 40 | 23, 29 | 40 | a named combo, double points |
| 41 | 36 too cold | picture; Follow me | 42, 43 | 33 | 43 | control in both directions |
| 42 | 37 edge bonus | picture: a win just inside the cold edge | 43 | 36 | 44 | bonus points |
| 44 | nothing new | three rules again, one picture each | | 25, 26, 36, 37 | the test of 19 to 43 | the end of the second world: Surge is done |
| 45 | 38 Echo | pictures: one in, two out; twice: four; Follow me | 46 to 50 | 32 | 49 | many out of one |
| 46 | 39, 40 fast copies *(two halves)* | cue, pictures, Follow me (new) | 47 to 50 | 23 | 49 | copy and dot land in the same moment |
| 47 | 55 an Observer for both types; 41, 42 Quantum Collapse *(three things)* | cue, one picture each (new cue; no Follow me, one wave would play 9 seconds) | 48 to 50 | 25, 29 | 50 | a second named combo |
| 48 | 43 third type; rest | cue, pictures; Follow me | 49, 50 | 42 | 50 | three streams, one Tide |
| 49 | nothing new | "every copy heats the gauge" (moved here from 45) | | 32, 38 | the test of 38 to 40 | |
| 51 | 44, 45 Prism *(two halves)* | cue, pictures; Follow me | 52, 53 | 25 | 53 | pieces for two Observers |
| 54 | 46 the circle of types | cue; one picture with all four changes; Follow me | 55, 56 | 45 | 56 | making the type that is asked |
| 55 | 47 combo of three | cue, pictures, Follow me (new) | 56, 62 | 34, 44 | 62 | triple points |
| 57 | 48 to 50 the waiting Observer | cue "a skipped Observer asks for more"; pictures: skipped, one more; fed, one less; a Prism only turns 1s and 2s; Follow me | 58, 59 | 16 | 59 | it comes back when fed |
| 58 | 51 Full Spectrum | cue, pictures, Follow me (new) | 63, 64 | 47 | 64 | five times the points |
| 60, 61 | nothing new | | | 26, 31 to 33, 36 | | |
| 62 | 52 one group, one combo | pictures: the three combos, then "two combos in one Tide: only one counts" | | 34, 42, 47 | the test of the combos | all three combos on one board |
| 63, 64 | nothing new | | | everything | the top of the stairs | the game's name, reached: Equilibrium held |

#### What the fresh readers did

A first group of eight fresh readers (Haiku, low effort, each new to the game) read the screens in the order a first visit shows them: four on version 0.42.0, four on the new words. Their reports are leads, not proof.

- On both versions they follow "Follow me" and "Now tap the Observer" without trouble, and they like the short, countable steps.
- On version 0.42.0 they would stop at 3, 9, 19, 24, 35, 54 and 57. On the new words 3, 9 and 54 are no longer stops; 54 became one of the clearest pictures ("made the loop clear without words"). At 19 and 24 the words now hold, and the reader lost the thread on the board itself: the line spoke of a frame that was not drawn yet, beside tags and counts nobody had explained. That is point 22, and the board's drawing (section 3, F). What was left at 10, 12, 32, 35, 38, 41, 47, 55 and 57 led to points 20, 21 and 23 and a second round of sentences.
- **A second group of five** read the repaired game (levels 1 to 58 and the hints). What works now: "the demonstration taught me more than the text", the framed cell, the green ring at 3/3, "Tap Pulse or the Observer", one Kin that turns both streams, the dots under the hint lamp, the second press of Hint. Where they still stopped, and what I did:
  - The first card had three unknown words and no goal, and "Now tap the Observer" did not say what the tap does. Now it says "Now tap the Observer to send the stream."
  - At 24 one could not see which Observer takes which type. The marks inside the Observers are now about 1.5 times larger.
  - At 32 "Refined" had no purpose. Now the picture says "Refined 3s and 4s earn three times the points".
  - The third press of Hint left it open whether the piece is already on the board. Now it says "put", and the proposed piece has a dashed edge.
  - The dots on Rewind had no meaning. Now a lesson step says what one dot does.
  - Still hard for them: level 47 (it teaches three things at once) and the last cards of 58. These need new boards (see "For later").
- **A third group of five** read all 64 levels once more, after the second round of repairs. No level stops all of them now. Where one still stopped or misread, and what I did:
  - Level 3, "take it back": taken for "undo". Now "keep tapping a Kin to remove it".
  - Level 19: the second picture already showed the word "merge", the idea of level 20. Now the two streams arrive one after the other, and the picture only shows that one Kin turns both.
  - Level 29, "at most 9: the rest is lost": read as a limit of the Observer. Now "A Kin holds 9: more is lost".
  - Level 35 is still the steepest stair: chaos, the two ends and the zone come at once. The first card now ties the word on the gauge to one thing, "Chaos is heat". The rest needs a smaller first board (see "For later"). (A later group got one card more: see below.)
  - Level 37, "Lost ones heat it most": which ones, and heat what? Now "Lost particles heat the gauge most".
  - Level 62, "Two combos at once: only one counts": when is that? Now "Two combos in one Tide".
  - Level 63, "One of each: rebuild every wave": a rule and nothing to do. Now "Only one of each: drag them between waves".
  - They liked: a tap on the Observer that turns it green, "PERFECT WAVE", "each unused Kin earns 50 points" as a clear goal, "Take the Tide away: tap it until it goes", the pictures of 48, 55 and 57, the combo cards of 62, and "the one-line cue above each level made each new idea easy to take in".
- **A fourth group of six**, on 24 December, looked at the repaired hints and lesson cards tap by tap: the light bulb once, twice, three times. Where they stopped, and what I did:
  - Level 35: "Chaos, Basis, Equilibrium and Overlord are labels I do not understand, and I have no idea how the gauge affects winning." Now four cards: this gauge shows the heat; to win, end in the middle; particles heat it; the Tide cools it. A new reader could then say it: "I must keep the chaos marker inside the green Equilibrium box in the middle of the bar, by placing a Tide."
  - The proposed piece still looked like one that stands there (levels 21, 33, 43), because its arrow was as solid as a real one. Now its arrow head is hollow. No reader after that took it for a piece.
  - "Tap a piece, then an empty cell." Which piece? Now the line names them: "Tap Kin [+] or Tide [-], then an empty cell."
  - "I might not notice the Tide tile is needed first." Now the words give the order of the taps, and the tile wears the same frame as the cell. The next reader: "The highlighted tile plus the framed square made a clear two-tap step, and I felt I had learned a move."
  - "Observers 0/1" in the header beside "0/3" in the ring: two counts for one thing. Now the header counts Observers only on the 16 levels that have two.
  - The first tap's sentences of levels 8, 12 and 21 spoke of "the live stream" or of a turn without saying of what. All three are rewritten. Level 8 now starts from what level 1 taught: "A Kin turns a stream. Turn the x3 stream to the 3 and the x2 stream to the 2."
- **One more reader** looked at the finished version of levels 1 to 14, 21 and 24. "Follow me" gave them "exactly one next finger action", and about the bulb they said: "each tap said more, and each time I could act". One sentence still stopped them, the first hint of level 24, because it held three ideas. Now it is "This stream is for the upper Observer. Put the Kin just below it, facing up."
- **The last reader** looked at the bulb's three presses once more, on levels 24, 26, 29, 34, 40 and 43 (25 pictures). "When the hint named the framed cell and the frame was drawn, I knew exactly where to tap. These are the moments I felt I had learned something." Four things still stopped them, and each is repaired:
  - "Turn a Kin in the lit stream": the piece hid the light of its own cell, so the empty cell before it looked like the lit thing. Now the light goes all round the piece.
  - "Put Kin [+] in the framed cell, then tap until it faces up" beside the pale picture of the piece: does it stand there already? Now it is one act with one end: "Tap the framed cell until Kin [+] faces up."
  - "By the end one Observer gets 3 of 6 at most." Now: "Like this, one Observer ends with 3 of 6 at best."
  - The first hints of levels 26 and 29 spoke of "Frequency's row" and of leading a stream "past it". Now: "Lead Frequency's stream up to the top row. A Kin there sends it to the right." and "Does a Kin get more than 9? Send one of its streams another way."
- The real proof is a person. The next step is a playtest: watch five people play levels 1 to 14 on their own phone, say nothing, and note where they stop.

### The jumps in build 0.42.0, and the fix for each

Fixed (words, pictures, and the moment a control appears):

1. **Level 1 never says the goal.** "Particles fly straight and miss" names neither the Observer nor the stream, and the next line on the board says "tap the Observer". Now: "Bring the stream to the Observer", "A Kin turns it toward the Observer".
2. **Level 3: "after up, a tap takes it away".** Up what? Now: "keep tapping a Kin to remove it" (a first version, "to take it back", still stopped a reader).
3. **Level 7: "the stock is tight".** Now: "you have only two Kin".
4. **Level 10 asks for the best and hides it.** The count of pieces appeared only after the first win. Now it is on the screen from the first visit, and the cue says what to do for what: "win with 2 Kin to get 3 stars".
5. **Level 11's first picture repeats level 1.** Now it shows what is new: the next wave comes from elsewhere and misses.
6. **Level 14 brings the clock, the Pulse button and the piece count together, and Pulse seems to replace the Observer.** Now the count comes back on 15, and the last picture says "Tap Pulse or the Observer".
7. **Level 19 brings the crossing, the score and the star limits together.** Now the score appears on 12, one level after the first stars that come from points, and says so: "Now your score earns the stars". The two pictures of 19 now say what the player can do: beside the crossing a Kin turns one, on the crossing both.
8. **Level 24 speaks of a "type" before showing one.** Now the first picture shows the new type and its name.
9. **Level 29 brings the limit of 9 and Rewind.** Now Rewind appears on 30, with a picture that points at the button.
10. **"Density", "dense", "cluster", "note".** Never explained. Now every text, the spoken ones too, says the number (1s and 2s, 3s and 4s, 5 and up, a 9) and "type". Three level names of yours still hold the old words: see section 7.
11. **Level 32 brings the Tide and says "Refined" without a reason.** With the reason moved to 33 a reader stopped at 32: "Refined, what for?" Now the picture that shows the mark says what it is for, and 33 shows it on the score.
12. **Level 35 is where a reader stops: chaos, order, zone, Overlord, Basis on one screen.** Now it uses one picture everybody has, a thermometer, in four cards with one idea each: "Chaos is heat: this gauge shows it", "To win, end in the middle: Equilibrium", "Particles heat the gauge: too hot ends the try", "The Tide cools it down".
13. **Practice levels repeat the lesson word for word** (34, 36, 37, 39, 40, 42, 43). Now each shows its own idea in one picture: the 3s change sides (34), what arrives heats the gauge (36), lost dots heat it most (37), dots that were not gathered first are shattered (39), the busy stream changes (40), the bonus near the edge (42), the same at the hot edge (43).
14. **Level 38 shows a picture that repeats 32 (a Tide destroys small dots).** That one is gone. The picture of the halving stays: it is new there.
15. **Level 41 has four pictures for one new thing.** Now two. The edge bonus waits until 42.
16. **Levels 46, 47, 55 and 58 bring a new rule but look like practice**, with no cue and no Follow me. Now all four have a cue, and 46, 55 and 58 have Follow me.
17. **Level 48 has five pictures, 57 has six, 58 and 60 have five.** Now two or three. (62 keeps four: it is the recap of the combos. The last of them, "same step, one group: one combo only", showed neither a step nor a group; now it says "Two combos in one Tide: only one counts".)
18. **Level 54 shows two changes of type in two lanes; the reader was lost.** Now one picture shows all four changes under each other.
19. **Level 57: "Unfed: one more. Fed: one back."** Now two whole sentences with a picture each, first and not fifth: "Skip an Observer: it asks for one more", "Feed it: it asks for one less".
20. **Tide, Echo and Prism arrive without an introduction**: the first caption already used the name. Now each says "New piece: ..." first, as the types do.
21. **Perfect Loop and Quantum Collapse are names without a noun.** Now "a combo, the Perfect Loop".
22. **"Tap the framed cell" stands on the line while the demo still plays and no frame is drawn.** Now the line says "Watch the moves" until the frame comes.
23. **The gauge contradicts its own lesson**: too hot is red in the text, but the hot end of the gauge was blue and the cold end red, and the lesson's gauge had other names and another shape than the one on the board. Now it is one thermometer everywhere: cold and blue on the left, hot and red on the right, the middle zone green.

24. **The gauge's diamond was explained nowhere.** It is the best help on the board from 35 on, because it shows where the wave will end before you send it. Now level 36 says so in one picture.
25. **Level 47 hides a new rule.** Its Observer takes two types, and nothing said so. Now the first picture does.
26. **The dots on Rewind had no name**, and the refusal said "Not enough stamina", a word no lesson uses. Now level 30 says "Each dot on Rewind takes back one wave", and the refusal "Rewind has too few dots left. They come back when you get further than before."
27. **The board offered the pulse when the wave could not succeed.** At the opening of 83 of the 166 waves the line said "Press Pulse to send this wave", and doing so ended the try. Now the line says what the wave still lacks ("Add a Kin [+], or move a piece. Like this, the Observer ends with 2 of 3 at best."), and when no wave can bring the number any more it says so and lights Rewind or Restart. While the game is about to show the moves it says "Watch the moves, then make them."
28. **Hints that were true only in one wave.** The level's own hint of 21, 34, 39, 49, 50, 59 and 61 named a cell or a stream that loses one of the waves. They were found by playing each hint by the letter. Now each is true in every wave.
29. **A hint asked for a tap on the framed cell while another piece was in hand.** The player put down the wrong piece. Now the hint and Follow me name the tile first, and the tile wears the frame until the piece is in hand.
30. **A proposed piece looked like a placed one.** A dashed edge alone did not tell them apart. Now its arrow head is hollow as well.
31. **A later wave opened with "Press Pulse to send this wave", and the board of the wave before.** Every later wave needs a change, so doing what the line said lost the try (found by finger on 43, 45, 47, 58 and 59). Now the line asks for a change first: "Add a Kin [+], or move a piece. All set? Press Pulse."
32. **The first press of Hint showed nothing on 23 waves,** because the piece to move stood where no stream runs. Now the stream it goes into is lit: "A piece stands where no stream runs. Move it into the lit stream."
33. **A hint asked for a move on a board that already won.** Now it says so first: "This board wins already. Press Pulse, or tap the bulb for more points."
34. **Hints that no phone showed in other languages.** A phone held upright has two lines for a hint. On levels 1 to 32, 49 of the 224 texts needed a third (Russian 10, Dutch 12, Polish 8, Ukrainian 11, Romansh 7, Hebrew 1, English 0), so the player read "Put a Kin in the lit stream." instead of the level's own hint. Level 18's was seen in English only. Now all 224 stand whole on every phone from 360 points up, and tests keep it so. On the narrower phones (360 and 375 points), where 63 and 33 texts still needed a third line, the hint takes that line where there is room, or slightly smaller letters. Another machine reader then held every changed translation against its board, and 15 were corrected. (Levels 33 to 64: section 8.)

## 5. Speed

Measured with the old and the new web version on the same computer, as a phone-sized window. A phone is several times slower, so read the change, not the numbers. No real phone was measured.

| | Before | Now |
|---|---|---|
| Download on a phone | 15.2 MB | 9.4 MB (38% less) |
| Longest stop of the picture after Continue, to level 1 | 981 ms | 86 to 110 ms |
| Longest stop after Play, to level 1 | 734 ms | 84 ms |
| Things drawn a frame, level 14 / level 45, at rest | 218 to 231 / 447 | 75 to 81 / 112 to 118 |
| Things drawn a frame in a pulse, level 45 | about 525 | 132 |
| Work a frame with the computer slowed 4 times: level 14 / 45 at rest / 45 in a pulse | 11.3 / 11.2 / 23.4 ms | 6.8 / 8.0 / 17.6 ms |
| Pixels a phone with 3 pixels a point must fill | 1206x2037 | 804x1358 |
| All sounds ready after opening, normal / 4 times slower | 16 / 41 s | 5 / 19 s |
| Memory of the page / of the drawing, level 64 | 932 / 186 MB | 920 / 170 MB |

What did it: the next screen is loaded while you read the first one; each light is prepared before it is needed; everything with many lines is drawn as one shape; at most 2 pixels a point; smaller files.

Not better: the start itself (about 2.3 s of work on this computer), and opening a large late level (two short stops of about 0.1 s).

## 6. Tests

Every group ran on the finished version, each in a home folder of its own, so these runs did not touch your save or your settings. (A few small probes on 22 and 24 December had no folder of their own. They wrote only log files into the game's folder on this computer. Your save there is still the one of 17 December and your settings are those of 2 December.) One of the unit tests, about how the sounds are made, depends on time: it failed once while everything else ran beside it, and passed when the unit tests ran alone. The table shows that second run.

| What is checked | Checks | Failed |
|---|---|---|
| Rules, texts, layout sums (unit tests) | 2,546 | 0 |
| All 64 levels: the stored solution wins with 3 stars, every wave needs a change, the hints alone win every level | 256 | 0 |
| The board played by tests: moves, taps, hints, lessons, Follow me, rewind, clock, rotation, languages, all 64 levels from the title to the result | 10,109 | 0 |
| Title, level list, Settings, result screen, play data question, lesson card | 15,954 | 0 |
| Every part of the board screen in its place: 32 window sizes, letters at 1.0, 1.5 and 2.0 | 213,339 | 0 |
| Every control can be pressed: 12 phone sizes, 7 languages | 1,768 | 0 |
| Drawing of the board: marks, texts, arrows, crosses, pulses | 4,211 | 0 |
| No English left in another language, every text translated | 7 | 0 |
| Nothing cut off or squeezed: about 270 states at 13 sizes, 4 letter sizes, both contrast modes | 3,552 | 0 |
| The title at 12 sizes, 7 letter sizes, 2 languages | 8,962 | 0 |
| **Together** | **260,704** | **0** |

Also on the finished version:

- All 64 levels were played to a win in Chrome by a test finger with real touches, one after the other: 1,009 taps, none refused.
- 32 finger scripts in Chrome: double, shaking, slipping and cancelled touches, two fingers, swipes in every list, a finger that rests on Pulse or Skip. None pressed a wrong thing or lost a tap.
- The tests of the website: 107 passed.

## 7. Please confirm

These are my decisions. Everything is built and published this way; each can be changed back in a later version.

1. **When controls appear:** the score from level 12 (was 19), the piece count from 15 (was 14) and on 10 at once, Rewind from 30 (was 29).
2. **Four more levels with a "New:" line** (46, 47, 55, 58), because each brings a rule. Three of them also show the moves on the first visit (46, 55, 58). On 47 one wave would play for nine seconds, so it does not.
3. **The finger rules:** the tray gives a piece as often as you tap; a tap after taking a piece away puts it back (but not on the framed cell of a hint or of Follow me, where the framed step comes first); a piece slides from the tray; the round Turn and Remove buttons are gone; the first tap on a note from the last try only reads it; a tap on the framed control answers a lesson step.
4. **Three level names** still use words that no text of the game uses any more: 53 "Count the Clusters", 54 "Note Shift", 56 "Two Notes Away". My suggestions: "Count the 9s", "Type Shift", "Two Types Away". I did not change them.
5. **The play data question** is easier to read now (one short paragraph a sentence), but not one word is changed, because the text is your approved privacy text. The viewers found it long for a phone, and they missed a plain first sentence that says what the question is about.
6. **At most 2 pixels a point** on phones with 3: text and icons look the same, and the phone draws 2.25 times fewer pixels. The film grain has 16 steps.
7. **The line above the board tells the truth about a wave.** It no longer offers Pulse when the wave is sure to end the try. That is more help than before. If you want the trap back on some level, say which.
8. **A restart from a try that cannot be won** counts as a try for the help rules (the tutorial opens, Follow me starts). It is not sent and not saved as a play.
9. **"Piece" instead of "operator"** in every English text for the player. The six translations keep their word for it.
10. **Fewer lesson pictures:** 15, 17 and 18 got shorter, 42 and 43 have one picture each, 64 two. Level 36 got one more, about the diamond.
11. **The gauge is one thermometer:** cold and blue left, hot and red right, on the board and in the lessons.
12. **The drawing:** the Emitters have no tags any more, the marks of an Observer's types are larger, a piece that is only proposed has a dashed edge.
13. **Double taps.** Nothing can be pressed for a quarter of a second after something new appears under the finger, and a second tap on the same place within 0.3 seconds does not count then. A finger that stops a gliding list presses nothing. A finger that rests on Pulse or Skip while the wave ends does not send the next wave.
14. **Hints.** The first press lights the whole stream that the next press is about, or says in words what is wrong where no stream runs. A move has one arrow, the same in the hint, in Follow me and in the lesson. Where the piece is not in hand yet, its tile in the tray wears the same frame as the cell, and the words name it first. A level's own hint shows only on the waves it is true for; nine of them are rewritten.
15. **"The hint sees no way to win from here."** The hint knows the stored solution and the board as it stands, no other way. So it no longer says that a try cannot be won unless that is certain.
16. **The gauge says chaos in numbers,** now and after the pulse ("47% → 54%"). During a pulse it does not cross an end line unless the wave really ends there.
17. **The header:** stars fill from the left. A try that ended early keeps its wave ("WAVE 3 of 4"). The Observers count shows how many will be satisfied after this pulse, and it is there only on the 16 levels with two Observers: beside one ring "0/3" a second count "0/1" confused new readers. The piece count reads "Used 0 · best 4", short "0 · best 4", because "0/4" looked like a limit.
18. **Names on the board.** A sentence says "O1" or "O2" only where the board draws that name, that is where two Observers ask for the same number. Else it says "The Observer", "One Observer" or "This Observer".
19. **Plain words.** "Cascade" is now "pulse", a "turn" of the game is a "wave", what the player places is a "piece", what a Prism breaks off is a "part".
20. **The note for Safari and iPhones** ("The game works here. It runs more smoothly on a computer.") is shorter and stays away where there is no room for it. My suggestion: leave it out on iPhones altogether, because the page before the game already says it.

## 8. Still open

- **A real phone.** Everything ran in Chrome set up as a phone. The engine of Safari was checked too, on this Mac (WebKit 27.2) in a window of an iPhone's size: the game starts, levels 1, 14, 35, 47 and 64 look the same, level 1 was played to its result with finger events, pulses run smoothly, and the limit of 2 pixels a point works. An iPhone itself was not checked: the simulator asked for your permission on this computer and got no answer.
- **Real people.** The readers here were small models that play a newcomer. They find the obvious stops. The next proof is to watch five people play levels 1 to 14 on their own phone, say nothing, and note where they stop.
- **The own hints of levels 33 to 64 are too long for a phone held upright.** They take three to five lines and the line above the board has two. So on most of these levels the first press on the bulb writes a general sentence there ("Put a piece in the lit stream.") and lights the stream; the second and third press name the cell and the direction. A screen reader, a phone held sideways where there is room, and a computer give the level's own words. Shorter hints for these 32 levels are a writing job in seven languages; it belongs to the new late boards. (On levels 1 to 32 every hint stands whole from 360 points up, in every language: section 4. At 320x460 44 of the 224 texts still give way to the general sentence.)
- **Translations** are machine drafts. A second machine reader checked nearly all of them, but not every sentence of the last rounds (the newest hints among them). A native speaker should read them, above all the Romansh ones.
- **The smallest phones.** On an iPhone SE in Safari (375x553) the lines above the board (waves, points, goals) still scroll on levels 55, 62 and 64, at 320x460 also on 57 to 63, and with the text at double size on more levels. The help line, the board and everything you press always stay.
- **The words under Levels and Settings.** At the normal text size they stand on 58 to 64 of the 64 levels, depending on the phone. With larger text the level's name needs that room, and on up to 47 levels the two corner buttons show only their icon. Hint, Tutorial and Restart keep their words at every size but on levels 2 and 6. If you would rather lose the level's name than the two words, say so.
- **A cross right under the gauge.** A piece in the top row that points up sends its stream straight into the gauge. While you plan there is no room for the cross there, so only the piece's arrow says it (levels 44, 46, 48 and 62, phone held upright). In the pulse the cross shows on the piece itself.
- **Two sentences on the page before the game** are yours, so I left them: "The four operators" (the game now says "piece") and "Best on a computer with a keyboard. Phones work too." The second is worth a new look, now that the game works on a phone.
- **Level 45 after wave 2.** If the second type got nothing in the first two waves, it can only reach 12 of 14, and the line above the board does not say so.
- **Levels 2 to 10 show only their "New:" line on the first visit.** That is your decision of 17 December; their tutorial waits behind the button, and the moves come after two misses.

For the redesign of the waves (project 2), because it needs new boards:

- 45, 46 and 47 are three new stairs in a row; 48 is a rest, but no level practises one of them alone. Each needs two small practice boards.
- 35 has six starts and four waves; 36 has three and three. The gauge should be met on the smaller board.
- From 45 the boards are 8x8 to 12x12. On a phone held sideways their cells stay under 30 points. A first board for Echo, Prism and the waiting Observer fits 5x5 or 6x6.
- 32, 38, 46, 47, 51 and 57 each bring two halves of one piece. With new boards each half gets a level of its own.

## 9. After the release: build 0.43.1

Prepared on 25 December 2026. AI testers had gone through the published 0.43.0 (programs that play the game and look at its pictures, not people); these are the repairs of what they found, and one repair for screen readers that waited for the next build. No level, rule, score or saved progress changes, and the server stays as it is.

- **"Not played yet." after a miss.** The list of levels said it on a level you had tried and not won. Now it says "Not won yet."
- **The lesson after a win.** Two misses and then a win, and Retry opened the lesson again. It is help for someone who is stuck, so a level that has a star no longer opens it by itself. The Tutorial button always does.
- **The word "wave" on levels 1 to 10.** The hint said "this wave is ready" there, but the game explains waves on level 11. The word stood in more places on these levels: in what an Emitter says when you tap it, in "PERFECT WAVE" after a win (now "NOTHING LOST"), and in what a screen reader hears. In Dutch, Polish, Hebrew and Romansh some sentences also said "wave" where the English one says "pulse". All of these are changed. In Russian and Ukrainian the pulse itself is called «волна» and «хвиля»; that is the glossary, and it stays.
- **The hint when the phone turns.** It closed, and the next press on the bulb began at the first press again. Now it stands as it was, also when you change the language.
- **Screen readers in the browser.** With the arrow keys nothing was heard on the board. Now each cell is read. On the result screen Retry and Level select were listed twice; now once.
- **Error messages in the browser.** For the same reason the result screen and Settings on a phone held upright wrote error messages into the browser's console, more with every turn of the phone (742 in Settings after four changes of the window). A player did not see them, but the phone had to work for them. Now no screen writes any; only the six at the start of the game are left, from two tools of the editor that the web version does not contain.

While repairing this, a few of the tests turned out to have checked nothing since level 1 got a single pulse (build 0.42.0), among them the one for coming back from Settings. They run again, and they pass.

## 10. Then build 0.43.2, for players who listen

Prepared on 25 and 26 December 2026, after your "Yes" to fixing the seven gaps, and published on 26 December, after your word. AI testers had played the published 0.43.1 with nothing but the words that a browser hands to a screen reader. Seven things were missing or wrong there. For a player who looks at the screen four small things change: where the keys for picking a piece are named (above the board and in the key line under it), only those of the pieces the player has are; the keyboard's cursor is still where you left it after Settings, a turn of the phone or another language; "This try can't be won any more." is not hidden any more by the line about your last try's notes, and that line is right again after a lesson; and the setting "Show announcements as text", which is off unless a player turns it on, works like subtitles. No level, rule, score or saved progress changes, and the server stays as it is.

| What was wrong | What is heard now |
|---|---|
| A piece on the board was read without the way it faces | "Kin, plus, piece facing down, row 2, column 2" |
| The game moved the cursor and did not say where (third press of the hint, after Settings, when the phone turned) | "You are here: Empty cell, row 2, column 2." After Settings or a turn the cursor is where you left it |
| Some keys did nothing and said nothing | They say why: no piece is there, or no piece is left |
| The names of buttons grew old: a wrong count on a piece, no tab marked as chosen, an empty help sentence | They follow the game within about a second, and at once on the control you go to |
| A level opened without its goal | "Goal: Observer for Amplitude, row 3, column 3, needs 3 in total." From level 35 also "Chaos must end in the Equilibrium zone, 30 to 80 percent." The countdown is said before it, while its number is still true |
| An Observer that was ready said "0 of 2 delivered" and not where it is | "Observer for Amplitude, 2 of 2 after the pulse, row 2, column 3. Ready: tap or press Enter to pulse." |
| The numbers of a pulse did not add up: 3 enter, 1 collected, 0 lost | "1 particle collected, worth 3 in all. Nothing was lost." What a full Kin destroys, an Echo adds and a Tide takes away is said too, and how many particles an Observer turned away |

Independent AI reviewers then went through the repaired build six times, with several hundred keyboard sessions and more than 30,000 single steps (keys, taps, turns of the phone), most of them random. They found further faults, which are repaired as well:

| What they found | What happens now |
|---|---|
| A wave that made the level impossible to win was not called so, unless a hint was open | "This try can't be won any more. Tap Restart." Also after a rewind that does not help, and when the board opens again |
| After a change of the language on the board, a cell was named although the cursor was on the flag | No cell is named then |
| A click on the page's own element of a piece or a Settings tab did nothing | It does what a tap does |
| A tab or a tile could be announced as not chosen right after it was | It is right in the same moment |
| The setting "Show announcements as text" showed only the last of several sentences | It works like subtitles: at most two lines at a time, one part after the other. It stands where it covers less of the buttons (on a phone held upright at the top, over Levels, the flag and Settings), and any tap or key takes it away |
| A tap on that text pressed the button under it, which could leave the level or erase the saved progress | A tap on it only takes it away, also a double tap, or one that comes just as the text goes by itself |
| On small phones and on every phone held sideways that text lay over the help sentence | It is a little smaller and stands higher. With text at its normal size the help sentence stays free |
| Turning the phone took that text away before the level's goal could be read | The goal comes again after the turn, unless it had already been shown to its end |
| That text fell behind: old sentences lay over the result, and "Its countdown of 50 seconds starts in 2 seconds." came when the clock had long been running | What is over is not shown any more, and the sentence is "Its countdown is 50 seconds long." |
| "Press 1 to 4" on a level that has only two kinds of piece, or with no piece left at all; "1-4 pick" in the key line | Only the keys of the pieces you have; with none left, that and how to take one back |
| The countdown was not said after going back a wave, nor when a later wave opened again | "Auto-pulse in 50 seconds." With a hint on screen, for which the clock waits, it is said when the hint has gone |
| With reduced motion on, a lesson step could not be heard a second time | The Up key says it again, and the lesson names that key |
| Where an Observer had been waiting, the points of a wave did not add up to the score | They do |
| On a wave that can't be won any more, the line about your last try's notes stood where that should be said | The line says that the try is lost and how to go back; the notes are named on the next wave that can be won |
| After a lesson the line about your last try's notes spoke of frames that were not there yet, and after a restart out of a lesson it was missing | "Your notes start at wave 2." comes back after the lesson, and the line comes after the restart too |
| Where the phone was turned while a lesson was open, that line came back although it had gone, and it could stand where "Now Pulse" belongs | It comes back only where it stood before the lesson, and never hides that the board is ready |
| On a phone held sideways "Turn your phone upright for a bigger board." stood for four seconds on a wave that can't be won any more | The line says at once that the try is lost |
| The page's own Notes button, pressed behind an open lesson, made the game ask for a pulse on an empty board | The moves are shown first, as after a press on the drawn button |
| A click on the page's "Rewind" while it is off said nothing | It says why |
| Wrong or unclear wordings in Russian, Ukrainian, Dutch and Romansh | Corrected; a native speaker has not read them yet |

Still open: the drawn readouts above the board (score, waves, Observers, gauge, best count) are heard when they change, but a listener cannot go to them and read them again. And nobody has listened with a real screen reader yet: VoiceOver on a Mac or an iPhone, or NVDA on Windows, would be the next proof.

## 11. Build 0.43.3: every line true, every picture whole

Prepared from 26 to 30 December 2026. First came your "Repair them" to the small faults that three AI testers had found in the published 0.43.2. Then came your goal: finish, and audit the whole design for honesty and for appearance. So two audits followed: one read every written and spoken line and held it against what the game does; the other looked at pictures of every screen, on phones, tablets and computers, in both looks. Each repair was then attacked by a second reviewer. No rule, score, star or saved progress changes, and the server stays as it is. **It is not published.**

**The faults of the testers**

| What was wrong | What happens now |
|---|---|
| In Settings the keys did not move along the tabs as the spoken help says | They do: the tabs are one row, left and right move along it |
| On the result screen Tab came to a place that says nothing | Tab goes round through everything that can be pressed |
| Times did not add up ("0:17 + 0:01 = 0:19") | Every total is the sum of what is shown, and the last one is the real time |
| Continue on the first screen did not say where it leads | "Starts level 1, First Pulse." |
| Without a connection the installed game promised that it works offline | The page says that the game cannot be reached |
| R and X could turn or take away a piece that nothing on screen marked | They act only on a marked piece, else they say why not |
| The text for announcements lay on buttons | It lies where it covers nothing that is pressed, where there is such a place |
| Tab left the game for the browser's own buttons | It stays in the game |

**The audit of what is said**

| What was not true | What it says now |
|---|---|
| "This wave needs a change." on waves that could be won without one | "The hint has a change.", and only where the board does not win as it stands |
| A lost try sent you back one wave although that wave could not be won either | It names Restart there |
| "This cost the win." for a loss that did not decide it | Only where it did |
| "best 2" beside a win with one piece | Only your own number |
| "You never placed a Prism." to a player who had placed one and taken it back | "No Prism [/] stood on the board at a pulse. The best play uses it." |
| The rule of a perfect wave was told in part | The whole rule |
| The Hint button's description gave the hint of another wave | Only the hint that a press would give |
| "Show all controls" promised every control on every level | It says what it brings |
| Play data was called deleted where none had been sent under a number, or where the server had not confirmed it | It says which of the two it is |
| Levels 10, 43 and 57 taught something not quite right | Corrected |
| Four translations said less about your data than the English | They say the same; native readers have not checked them |

**The audit of what is shown**

| What looked wrong | How it is now |
|---|---|
| High contrast had a pattern behind the board | Plain ground |
| In high contrast numbers on particles stood on a pattern, and small broken-off pieces were black | Plain colour under a number; small pieces show their colour |
| The white frame round the board ran through the gauge on phones, and had room on some levels only | No level has it: every cell has its own white outline |
| The selected tab was the weakest box in high contrast | It has the strongest edge |
| The wave line stood left of the middle, its dots above the middle of the text | Both are centred |
| The key's number was larger than the piece in a tile, and touched it | The piece comes first; a number only where it fits clear of it |
| The help for keys shone through an open lesson | It is hidden during a lesson |
| The frame round a control in a lesson lay on the window's edge | It keeps clear of the edge and of the words |
| The list of levels opened on half a row | It opens on a whole line, also on the last world |
| In Settings on a phone held sideways the head changed from tab to tab, and a page opened a few points off | One head (in very large type on the smallest phones it can still differ), and a whole line at the top |
| A result was squeezed in a wide window, its tables did not line up | It uses the width; the columns line up where they fit |
| The picture on the title had numbers under other particles | The numbers lie on top |
| With a keyboard, a stream's count ("x3") covered the arrow of the piece about to be placed | The count moves on along its stream, where it has another place |
| On phones the text of a result could, rarely, stay tiny after a wrong first measurement | It grows back (at the normal text size) |
| An announcement on screen (Settings, Screen reader) lay on a control in Settings on most phones held sideways while the status line spoke, on many upright ones, and over the board on Levels and Settings | It stands where nothing is pressed: checked on every Settings tab and every level, in three text sizes |

**Left as it is, and why**

- In a lesson an announcement lies on the row over the card. Any tap takes it away.
- In a tray of four pieces in the narrow 960 x 540 window the tiles show no key numbers; the line above the board names the keys.
- With text larger than normal, the rare tiny text of a result on a phone is not caught; it was never seen there.
- Hebrew, Russian, Ukrainian, Polish, Dutch and Romansh wait for native readers.
- The landing page's words are unchanged. Cloudflare's visitor counter is still blocked by the site's own rules; that is your decision.

### Build 0.43.4: points left above in 0.43.3, and large text

| What was left | How it is now |
|---|---|
| On a phone held sideways an announcement lay on the Levels button | It takes the free middle of the side column, off Levels, the level's name, the gauge and, at the normal text size, the help sentence |
| "Show all controls" does not show all of them (Pulse stays away on the first levels) | "Show controls early", as the text under it says, in all seven languages |
| Level list on an upright phone, largest text: the line under the list took four or five lines, more room than the list | Three lines at most, in a type never under its normal size |
| Result in a low landscape window, large text: "Score 140. Best / score 140.", a heading on two lines, and "This is your best run." cut off | The score breaks after its sentence, the heading is one line, the column shows whole up to text size 1.5 |
| Opening note, large text: Continue cut through a line of the note | The note ends between two lines |

### Build 0.43.5: points of the UX audit of 2026-12-30

| What was wrong | How it is now |
|---|---|
| Pulse looked the same when its press loses the try | An outline while it would lose the try, filled otherwise; it can always be pressed |
| After the second miss the reason gave way to the demo after 0.3 s | It stands for 2.5 s first; an edit ends the wait |
| Nothing said that a tap skips the pulse on levels 1 to 13 | "Watch the pulse. Tap to skip." |
| "Turn your phone upright for a bigger board." also where upright is smaller | Only where the phone's screen really gives larger cells |
| "Chaos ends at 62%: too much." beside a gauge that says hot and cold elsewhere | "too hot" and "too cold" in every line |
| The lessons' small Observer was purple, on the board it is a pale ring | A pale ring with a bead, and the Emitter likewise |
| Polish and Dutch: "you need 1,000 more points" where 1,000 is the whole score of the next star | The score to reach |
| 27 more wrong or misspelled sentences in the six translations (a waiting Observer asking for "one more particle", level 20's streams "head-on", a garbled privacy sentence in Polish) | Corrected; read whole by one independent reader a language, checked by another; still no native reader |
| High contrast: the lit ring ran over the word "Restart"; the time line of a quiet Pulse melted into its edge | The ring grows outward; the time line is a grey bar with no frame |
| Desktop: the cursor's ring cut a lost stream's cross in two | The cross is drawn above the ring |
| An empty line in the Summary after a try with fewer pieces than the best | Gone |
| Hints of levels 10, 27 and 28 that fitted a wrong cell, or stopped being true once one piece was moved | They hold on every wave they show on and at every stage |
| Russian and Ukrainian: the next star's whole score read as "more points"; Russian "Delete my play data" looked cut off; Dutch and Romansh did not say that sharing is a choice | Corrected |
| Hebrew: the stars of the result screen and of the level cards filled from the left | From the right, as on the board |

Corrected too, with the owner's yes (2026-12-30): four sentences of the landing page (when the age question comes, the number of the try in "Results only", the hash kept of a deleted number, the countdown from level 14).

Left to the late boards plan, which rebuilds these parts: the worth of a stream ("2 x 9"), a test that every Observer draws its shape, the words of the end plate, larger last seconds on Pulse. The play data card is unchanged: its text is approved word for word.
