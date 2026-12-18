# A simpler start: guided World 1, fewer controls, Russian that matches the board

Date: 2026-11-27. Status: approved by the owner on 2026-11-28, with pacing in place (25 levels kept). One release. The smaller open questions at the end take the recommended answer unless the owner says otherwise.

## Why

Players say Equilibrium is too complicated, too smart and has too many buttons. They get lost before they win anything. A tester's advice: nobody wants to read, so take the player by the hand to a win within the first minute, then open up and get harder. The owner likes how few choices the menus of tandem-noir.vercel.app offer. Russian players also misread the board world, because the Russian words do not match what the pieces do.

What we measured (recon, 2026-11-27):

- On level 1 today, the first Pulse is press 14 with the tutorial and press 8 without it. About 280 words are read before it.
- The level 1 HUD has about 17 controls, and level 1 needs 4 of them.
- Level 1 introduces about 10 ideas at once.
- On a Samsung S23 Ultra (384x682 points), the bottom panel takes about 40% of the height and the board about 39%. Level 1's tray shows dashed "x0" pills for operators the player cannot use. Pulse is a huge square, the rewind buttons read "3 of 3" and "■1", and the status says "Cascade step 2 of 7". Nothing is cut off. The hidden corner in the owner's screenshot is Samsung's screen recorder.
- 64 confirmed problems in `locale/ru.json`, most of them in the operator verbs and the word for a round.

## Goals

- First Pulse on level 1 in 2 presses, with under 30 words on screen before it. A win in the first minute.
- One new idea per level in World 1, learned by doing it on the board.
- The HUD shows only what the current level uses. A control appears on the level that introduces it.
- On a phone, the board gets the room the controls give up.
- Russian (and Ukrainian, which copies it) uses one word per thing, and each word matches what the player sees.

## Non-goals

- No new mechanics and no change to any rule of the simulation. Levels 6-25 keep their boards, solutions and stars. Their only changes are text: every intro becomes one sentence (see "Pacing"), level 8 gets a tutorial step for the density cap, level 14 gets a cue, an intro sentence and one tutorial step for Resonance (the verifier plays that step), and levels 12, 13 and 19 lose the misleading English words "excited" and "halves" (part 3). Every changed key is translated in all six catalogs.
- No new language, and no full review of nl, he, pl or rm beyond the shared faults (Tide "halves", "excited").
- No redesign of level select, Settings or the result screen. They change only where a control is hidden.

## Anti-goals (a failure even if it works)

- Players who use a keyboard or a screen reader lose a way to do something.
- A tutorial or text wall comes back on level 1 through another door (a dialog, a long cue).
- A returning player finds a control gone with no way to get it back.
- Old saves break, or tests are weakened to pass instead of moved to a level that still shows what they check.

## Constraints

- Spec section 15 rulings win over earlier sections. Where this design changes one (15.12, 15.14, 15.25, 15.30), the change is listed and needs the owner's yes.
- Proper names stay English in every language (spec 15.27): Kin, Tide, Echo, Prism, Amplitude, Frequency, Resonance, Decay, Emitter, Observer, Barrier, Basis, Overlord, Equilibrium.
- Every player text goes through `I18n`, and every new or changed English key lands in all six catalogs in the same change.
- Accessibility holds: keyboard and screen reader, 44 px targets, 12 px text, high contrast, reduced motion.
- `addons/` is never edited. The creator splash stays. When the play-data question appears is the owner's call.

## Approaches

- **A. Two releases.** The Russian fix first (small, quick), then the World 1 rewrite with the HUD reveal. Lower risk per release, but the World 1 rewrite writes new English that then needs a second round of translation.
- **B. One release (chosen by the owner).** Russian, World 1, the HUD reveal and the phone fixes together. New World 1 texts are written once and translated once against the new glossary. More to test at once.
- **C. Levels only.** Rewrite World 1 and leave the HUD and Russian alone. Cheapest, but the first screen keeps its 17 controls, so it misses the main complaint.

## Owner answers (2026-11-27)

- **Levels 1 and 2 stop opening the tutorial by themselves.** Yes. `TutorialPolicy.AUTO_LEVELS = []` (spec 15.30 amended).
- **Russian piece names get no gloss.** The look carries the meaning, the same as in every other language.
- **Pacing:** "make a bigger spread, so each layer of a new rule is a limitation the player competes with and has fun". Reference games: Pjatnashki (pazlyonline.com) and Tandem (tandem-noir.vercel.app). See "Pacing" below.
- **Buttons:** "each button that can use a universal symbol should be it". See "Icon buttons" below. This replaces the question of folding Menu, Restart and Settings into a popup: they become three small icon buttons and are not folded.

## What the two reference games teach

- **Pjatnashki** (15-puzzle): one board, one line of instruction, three controls. The rule is the board itself.
- **Tandem**: a black stage. The title is a small tile logo with one glowing dot, the name, a one-line tagline, one big CONTINUE button with "Chapter 1 · First Steps · level 2" under it, and four small icon buttons with a one-word label each (Daily, Levels, Trails, Settings). A level shows the chapter and level name, "0 moves · target 5", and **one sentence of rule** ("Your trail is a wall."). The board fills the screen. Under it are three round icon buttons (undo, hint, restart) and one line of key hints for keyboard players ("WASD to slide · Z undo · R restart · H help").
- Both games have the same lesson: the rule is one sentence, the board shows the rule, and the controls are symbols the player already knows.

## Pacing: one new limit at a time

Each new rule arrives as **one new limit** on a small board, in one sentence. That level makes the player meet it, and every later level keeps it in play while the next limit is added on top. The player competes with a stack of limits that grows one layer at a time. No level adds two unrelated rules. (our reading of the owner's answer)

**World 1 (Hum), levels 1-5, rewritten in place:**

| Level | The new limit (the one sentence) | What the player does about it | Control it brings |
|---|---|---|---|
| 1 First Pulse | "Particles fly straight." | place the one Kin on the glowing cell, Pulse | tray (Kin), Pulse |
| 2 Turn | "The Observer is round the corner." | tap the Kin again to turn it | Rotate |
| 3 Together | "One Kin for two streams." | put the Kin where both streams meet, so they add up | score and stars |
| 4 Its Own Type | "Each Observer takes its own type." | a new Emitter wakes in wave 2: drag the Kin to it | wave preview |
| 5 Barrier | "Barriers stop everything." | a Kin that helped in wave 1 now feeds a Barrier: remove it | Remove, Rewind |

- ~~The density cap of 9 leaves World 1. It is taught where heavy particles first matter, on level 8 ("5 or more" already lives there), as one more line of that level's tutorial. The builder checks with `level_slack.gd` that no stored solution in levels 6-10 depends on a player knowing the cap earlier; if one does, the cap becomes a cue line on that level instead. (our call)~~ (Superseded 2026-11-30 by spec 15.38: the cap of 9 comes back into World 1 on level 5, see the Pacing amendment.)
- Level 5 stays the World 1 exam: it uses every limit from 1-4 and needs a re-plan, so Rewind appears there.
- The table in "How the three parts fit together" follows this one.

**Amendment (2026-11-30): levels 1-10 rebuilt.** From the first run, clean board design (`2026-11-30-first-run-clean-board-design.md`, Part E; spec 15.38). The table above is replaced by this one for World 1, and levels 6-10 are rebuilt too (their boards, solutions and stars change; 11-25 keep theirs). The cap of 9 comes back into World 1 on level 5, which teaches Rewind; Barriers are shown on level 2 without a level of their own. From level 2 the header also shows par (the par chip).

| Level | The new limit (its cue) | What the player does about it | Control it brings |
|---|---|---|---|
| 1 First Pulse (3x3, 1 wave) | "New: a Kin turns a stream." | place the one Kin on the glowing cell, Pulse | tray (Kin), Pulse |
| 2 Turn (4x4, a Barrier) | "New: a Kin can face any way." | turn the Kins so the stream misses the Barrier (Z, 2 Kins) | Rotate, par |
| 3 Together (4x4) | "New: two streams can share one Kin." | put one Kin where both streams cross, so they merge | score and stars |
| 4 Its Own Type (4x4) | "New: an Observer takes one type." | turn the one Kin between waves for the second type | none (the wave preview list is gone, 15.34) |
| 5 At Most Nine (4x4) | "New: at most 9; the rest is lost." | split the junction: move one Kin, add a second | Remove, Rewind and To wave 1 |
| 6 Clean Cut (4x3) | "New: a Tide shatters small particles." | add the Tide in wave 2, before the Kin | Tide tile |
| 7 Pressure (5x5) | "New: too much chaos loses." | a loop of Kin, Tide, Kin | gauge |
| 8 Wave Collapse (5x5) | "New: Kin, then Tide: a Perfect Loop." | a Kin, then a Tide on the same particles | combo goal |
| 9 Close Call (5x5) | "New: too much order loses too." | take the Tide away in wave 2; end near an edge | none |
| 10 Balance Act (6x6) | no cue (practice) | rebuild every piece in wave 3 | none |

**Levels 6-25: the same boards, one sentence each.** Their boards, solutions and stars do not change. Each level's `"intro"` becomes its one new limit in at most 12 words, in the style of "Your trail is a wall." ("Tide shatters small particles.", "Keep the gauge in Equilibrium."). The longer explanation that is there today moves to `"hint"` and the tutorial. A level with no new limit (a boss level) says what it asks of the player in one sentence ("Five waves. Keep both streams apart."). Text only: every changed key is translated in all six catalogs. (our call)

**Why not more levels.** True two-levels-per-rule needs more levels: World 1 at 10 levels, 30 in all. That renumbers save keys, breaks "5 worlds of 5" (`GameTypes.world_of()`, level select's fit, the verifier's "all 25", telemetry level numbers and the server's measures). It is a release of its own. It is listed as owner decision 1, with "in place" as the recommendation.

## Icon buttons

Every button whose job has a symbol the player already knows shows that symbol instead of a word. The word stays as the accessible name, in the tooltip, and in the key hint line. (owner's answer)

| Button | Symbol | Still a word? |
|---|---|---|
| Menu | ☰ (three lines) | no |
| Restart | ↻ (circular arrow) | no |
| Settings | ⚙ (gear) | no |
| Hint | 💡-style bulb, drawn | no |
| Tutorial | ? in a circle | no |
| Rewind | ↶ (undo arrow) | no; its pips stay under it |
| To wave 1 | ⏮ (back to start) | no |
| Rotate | ⟳ (arrow round a dot) | no |
| Remove | ✕ | no |
| Language | the flag (already) | no |
| Pulse | ▶ (play) | yes, "Pulse" beside the ▶ where it fits; ▶ alone on phones narrower than 400 points |
| Title: Play | none | yes: the one big word button, with "Level 3 · Together" under it, like Tandem's CONTINUE |
| Title: Levels, Settings | grid, gear | yes, one small word under each icon (as Tandem) |

- **Drawn in code, not a font.** A new `src/ui/hud_icons.gd` (`HudIcons`, pure drawing in the style of `brand_symbol.gd`) draws each symbol as strokes from the button's ink token. So high contrast, the colour-blind modes and font scale keep working, and no emoji font is needed on the web. (our call)
- **Size.** An icon button is round and at least 44 px. Phones get room back: three icon buttons take the width that "Menu", "Restart" and "Settings" took as words.
- **Keys.** Icon buttons carry no keycap. Instead, one line of key hints sits under the board for keyboard players ("R turn · X remove · B rewind · H hint · T tutorial · F5 restart"), made from `KeyBindings`, hidden on touch phones (`KeyHints`). The tooltip keeps its key sentence. (our call)
- **Right to left.** Arrows that mean time (↶, ⏮, ↻) are not mirrored in Hebrew; they point as on a media player. (our call)
- **Screen readers.** `accessibility_name` stays the word ("Restart"). Nothing a screen reader hears changes.

## How the three parts fit together

The parts below were drafted separately and then checked against the code. Where they touch, these rules hold:

**One reveal table** (`HudReveal`, part 2), keyed to what World 1 (part 1) teaches:

| Level | Teaches | Controls added |
|---|---|---|
| 1 | place, Pulse | board, wave readout, tray (Kin only), Pulse, Hint, Tutorial, Restart, Menu, Settings (all icons but Pulse) |
| 2 | rotate | Rotate |
| 3 | streams add up | score and stars |
| 4 | a second type, move (drag) | wave preview list |
| 5 | Barriers, remove; the World 1 exam | Remove, Rewind and To wave 1 |
| 6+ | as today | everything the level's data uses (operators, gauge, combos, timer) |

**Amendment (2026-11-30):** with levels 1-10 rebuilt (spec 15.38), level 2 also brings the par chip (`HudReveal` id `ParChip`), level 4 brings nothing (the wave preview list is gone, spec 15.34), and level 5 teaches the cap of 9 and Rewind; see the amended Pacing table above.

Keys of a control not yet shown still work (part 2). Rewind appears on level 5, where it first earns its place (our call). On levels 1-4 a touch player undoes with Restart or by dragging a Kin. This replaces part 2's "rewind from L1" risk note.

**One line of news per level, from the level file only.** Levels 1-5 each get a hand-written cue of at most 40 characters that names the new limit, for example "New: Barriers. Hold a Kin to remove it.". `HudReveal` makes no player text: part 2's generated "New: %s." line and its `I18n.join_list()` are dropped. ~~Level 8 gets no new line and stays off `CUE_LEVELS`.~~ (our call; superseded 2026-11-30, spec 15.38: level 8 has a cue and is in `CUE_LEVELS`.)

**No tutorial suffix on levels 1-5.** Today `GameBoard.cue_text()` and `cue_short_text()` always add "Press T for the tutorial." / "Tap Tutorial.". On levels 1-5 the cue is shown alone: the Tutorial pill is on screen anyway, and the suffix would put the tutorial back on level 1 through another door. Levels 6+ keep the suffix. This replaces part 1's "while the Tutorial pill is hidden" rule. (our call)

**On-screen words.** The English timer text "Replay %s" stays as it is (so `test_wave_timing_smoke:416` holds), and if owner decision 4 hides the timer, it shows only on levels 21-25. The on-screen replay status becomes the new key "Watch the pulse."; the spoken text keeps "Cascade step %d of %d.". Russian: «Смотрите на волну.» on screen, «Шаг %d из %d.» spoken, «Полёт %s» for the timer until the native reader confirms or replaces «Полёт». Part 2's "Pulse %s" is dropped. (our call)

**One tooling fix.** `screens/shots.gd` multiplies `root.size` by the screen scale (part 2). It is listed once.

**"Др" under a bead.** It only shows under reduced motion. Drifting, the default state, gets no letter in any language (parts 2 and 3).

## Part 1: Guided World 1 (levels 1-5)

### What the player gets
- **Level 1, "First Pulse":** a 5x5 board with one Emitter, one Observer and one Kin, already selected. One cell glows softly. The player taps it, and the Kin lands facing right, toward the Observer. The status line says "Now Pulse." Two Pulses win 3 stars. That is 2 presses to the first Pulse and 3 to the win. No tutorial opens.
- **One new idea per level, learned by doing.** Each level opens on the board with one short cue line. The board shows the new thing: a new piece, a new plate.
- **Level 2, "Turn":** the Observer is round the corner, so the Kin must face down: the player taps it again to turn it. Nothing else is new.
- **Level 3, "Together":** two Amplitude streams and one Kin. Placed where both streams meet, the Kin adds them up ("x2" on the bead). Score and stars appear here, because adding up is what earns them.
- **Level 4, "Its Own Type":** Frequency arrives, with a second Observer that takes only Frequency. A new Emitter wakes in wave 2, so the player drags the Kin to a new cell. The wave preview first matters here.
- **Level 5, "Barrier":** Barriers arrive. A Kin that helped in wave 1 sends a later stream into a Barrier, so the player removes it (hold, or X). It is the World 1 exam: it uses every limit from levels 1-4, no single arrangement wins, and Rewind first earns its place.
- **Levels 6 and later keep their boards.** Each intro becomes one sentence (see "Pacing"). Level 8 gains the density cap of 9, and level 14 a cue for Resonance (see Decisions).

### Decisions
- Rewrite levels 1-5 in place and never insert levels. The save keys (`progress/*_<n>`, `tutorial/*_<n>`) and `GameTypes.world_of()` stay valid. (our call)
  - *Amendment (2026-12-17, owner):* "never insert levels" is overturned. The practice levels already inserted levels (main spec 15.40, 2026-12-12), and the first world's approach 2 (`2026-12-17-first-world-design.md`, Part A; main spec 15.41) inserts nine new boards, levels 2-10, after level 1 and moves every later level up by 9 (64 levels). The save keys move with the levels once (`SaveManager.RENUMBER_V5`, `LEVELS_VERSION` 5), and `GameTypes.world_of()` follows `WORLD_SIZES` = 31, 13, 6, 9, 5. Levels 1-5 of this design are now 1, 14, 19, 24 and 29.
- Do not pre-place operators. `"operators"` exists only inside a tutorial `"demo"` (`src/levels/level_data.gd:239`), and `KNOWN_KEYS` (310-314) has no top-level `operators` key. (our call)
- A level with exactly one operator type in stock starts with it armed, through a new silent path: it sets `_armed`, refreshes the tray, logs nothing, announces nothing, and does not call `_set_plan_status()`. The path runs again after Restart, rewind and resume, because `_armed = -1` is reset at `game_board.gd` 913, 1499 and 2675. Calling `arm_operator()` (1438) is ruled out: it logs a `"select"`, which is a `PLAYER_KINDS` event. That event would end the cue on frame 1 through `_log_add()` (5679), and a level left at once would be sent as `incomplete`. (our call)
- `_place_dir` goes back to `DIR_RIGHT` at level start and on Restart. Today only its declaration (652) sets it, so a rotate (3364) or a pick-up (1527) carries over. (our call)
- A new level key `"guide": true` (level 1 only) adds the guide glow on wave 1 until the first placement. The cell comes from `HintPlanner.target_arrangement(level, 0)`. The keyboard cursor starts on that cell, and the entry announcement names it. Level 2 has no glow, because there the default facing is wrong. (our call)
- The glow is not a hint. It does not call `note_hint_used()` and does not log `"hint"`. (our call)
  - *Amendment (2026-12-11, owner):* the glow and the `"guide"` key are unchanged, and level 1's first visit is as above. Separate from it, levels 1-4 now play each wave's moves on the board ("follow me") on a start after one finished try that was not won, until the first win; level 5 never (main spec 15.30, amended the same day). It needs no level key and it is not a hint either: it does not call `note_hint_used()` and logs nothing (our call). Level 2 still has no glow; on a first visit its wrong default facing is still the player's to find.
- `TutorialPolicy.AUTO_LEVELS` becomes `[]`, and `REASON_FIRST_VISIT` is removed as dead code. The two-fails rule, the T key and the Tutorial pill stay. This amends spec 15.30. (owner: yes)
- Levels 1-5 get a cue that starts with `"New: "` and is at most 40 characters, prefix included. `cue_text()` and `cue_short_text()` (`game_board.gd` 1147-1164) add no tutorial sentence on levels 1-5. This also amends spec 15.30. (OWNER)
- `"intro"` has 15 words or fewer, and `"hint"` has 20 or fewer. Tutorials have 2-3 steps with captions of a few words. Captions are required (`src/levels/tutorial_data.gd:350`), and screen readers need them. (our call)
- `LAST_LEVEL_ALLOWED_STATIC` goes from 1 to 3, so levels 2 and 3 can be won with one arrangement. Re-planning is the limit that level 4 brings, so the escalation rule (spec 15.12) starts there. This amends spec 15.12 and follows the owner's pacing answer. (our call)
- Level 1 has 2 waves, not 3. (our call)
- Level 5 keeps only two particle types. Green next appears in level 14 (`world_3/level_14.json:27,43`) with no introduction, so level 14 gets a cue ("New: Resonance..."), an intro sentence and a tutorial step. (our call)
- The 30-word target counts from the board only. The splash stays. When the play-data card appears is decided by the owner. (OWNER)
- Old stars and best scores on levels 1-5 are either kept or reset. (OWNER)

### What changes
- **Level data:** rewrite `src/levels/data/world_1/level_01.json` to `level_05.json` (board, `solution`, `stars`, `tutorial`, `cue`, `intro`, `hint`, `_design`). Levels 1-3 set `"allow_static": true`. Levels 4 and 5 must not.
- **Levels 6-25, text only:** each `"intro"` becomes one sentence of at most 12 words (see "Pacing"); the rest moves to `"hint"` and the tutorial. Level 8's tutorial gains a step for the density cap of 9 (the verifier plays it). Boards, solutions and stars do not change.
  - Proposed level 1: grid [5,5]. A red Emitter at [1,0] faces down with `"wave": [1, 2]` (per-wave counts). An Observer at [4,3] needs 3. Stock: Kin 1, the others 0. Solution: a Kin at [1,3] facing right. With nothing placed, the stream leaves the board.
  - With these numbers, the only winning layout is also the 3-star layout, so level 1 has no 1-star or 2-star win. The old level 1 had 2-star bends on purpose (`level_01.json:83`).
- **Level 14:** a cue, intro and tutorial step for Resonance.
- **`src/levels/level_data.gd`:** add `guide` to `KNOWN_KEYS` and the header. Change the `allow_static` doc to level 2.
- **`src/systems/tutorial_policy.gd`:** `AUTO_LEVELS = []`, drop `REASON_FIRST_VISIT`, and update the header.
- **`src/main/game_board.gd`:**
  - the silent arming and the facing reset;
  - the guide glow on the Overlay, decided by `LookLevel` (steady under reduced motion, an edge in high contrast);
  - the cue-suffix rule;
  - the short "Now Pulse." form written inside `_set_plan_status()`, so later calls do not overwrite it.
- **`tests/level_verifier.gd`:** the comment at 66, the constant at 67, the message at 220 and the warning at 231-232.
- **`src/levels/save_manager.gd:144`:** keep the legacy rule "finished counts as seen". It is harmless once no level opens its tutorial by itself.
- **Catalogs:** run `i18n_extract.gd -- --todo` for nl, he, ru, pl, uk and rm, merge each catalog, then `--prune`. The Russian lines follow the Russian part's glossary.
- **`project.godot`:** raise `application/config/version`, so the server can tell old level 1-5 data from new.
- **CLAUDE.md and spec 15.30 / 15.12:** update the parts on auto-opened levels 1-2, `CUE_LEVELS`, the cue suffix and `allow_static`.

### Tests and tools affected
- **Tools:** `verify_levels.gd` must pass all 25 levels with no FLAT rounds on levels 3-5. `hint_player.gd` must still win all 25. Re-measure world_1 and level 14 with `level_slack.gd`.
- **Unit tests that pass while level 1 stays valid** (recheck the values they assert): `test_level_data` (63), `test_level_verifier` (67-98, 180), `test_session`, `test_autoloads` (51, 75), `test_level_tools` (79).
- **Unit tests that must change:**
  - `test_debug_commands`: lines 582 ("turn 1 of 3") and 712, plus the score texts near 695 and 806. Line 150 is an in-test fixture and is safe.
  - `test_missed_pattern` (798-830): re-pick the spoilt cases `[1,0,1]` and `[4,2,0]`.
  - `test_tutorial` (199: `checked >= 4`; 612: a pulsing demo on level 1): move both checks to a level with keyed steps.
  - `test_tutorial_policy`: line 8's loop and `test_first_visit_wins_over_after_fails` (32-34).
  - `test_level_escalation`: the message at 197, the test at 210 and the assertion at 218.
  - `test_level_progression_format::test_cue_levels`: `CUE_LEVELS` becomes `[1, 2, 3, 4, 5, 6, 7, 11, 14, 16, 17, 19, 21]`.
- **UI smoke tests:**
  - `test_board_smoke`: the policy pass (3929-4038) and the Observer-light pass (~1898). The CAP LOSS pass (3771-3784) needs a 6 + 8 wave into one Kin in the new level 5. The level 4 Barrier pass (1840-1852) still holds.
  - `test_touch_hints_smoke` (268-272) and `test_rotation_smoke` (656-663) expect level 1 to open its tutorial by itself. Open it with `request_tutorial()`, and move the `caption_touch` and hold-ring checks to level 2 or 3.
  - `test_full_game` (287-301) follows the policy and survives, but it loses its Skip/Escape cover of an auto-opened tutorial. Add an explicit two-fails case.
  - `test_shell_smoke` (540, 1135, 1217, 1221, 1480): re-seed it from the new thresholds.
  - `test_result_tabs_smoke` (1486) needs a 2-star win: move it to level 3.
  - `test_hud_layout_smoke`: re-measure `CUE_LEVELS`, `CUE_CUT` and `STRIP_FALLBACKS`.
  - Re-run the wave-timing, debug and menus smoke tests and `smoke_autoloads`.
- **Sweeps:** `i18n_pseudo.gd` (the `record_result(1, 390, 2)` seed and the "static win below 3" state) and `screens/shots.gd` (`_tutorial_level`, the attempts on level 1) need a level that is not level 1. Fix the retina bug in `shots.gd` too: multiply `root.size` by the screen scale.

### Risks and open questions
- **Owner refusals.** If the owner refuses `allow_static` on level 2, level 2 must hide a re-plan, which adds a second idea. If the owner refuses `AUTO_LEVELS = []`, level 1 opens a tutorial before the first press.
- **Tray.** If the tray-hiding part does not land, three "x0" pills stay beside the armed Kin.
- **Telemetry.** The silent arming and the glow must not put events in `ActionLog` or `hints_used` (`play_report.gd:171`). The glow costs no score: `note_hint_used()` (`game_session.gd:583`) never touches score or stars.
- **Russian.** Every new key needs a real Russian line, so the Russian glossary must be settled first.
- **Not verified.** I have not run the verifier on the proposed boards. All numbers are design targets.

### Review notes rejected
- Point 8, second item: `test_a_level_without_a_tutorial_never_opens_one` does not break. It passes `has_tutorial = false`, and `open_reason()` returns `REASON_NONE` before it reads `AUTO_LEVELS`.
- Point 15, names: the old names "Crossed Lines", "Meeting Point" and "Critical Mass" are pinned nowhere in `tests/` or `screens/`. "Two Gaps" appears only as a literal argument in `test_hud_rail.gd:48-49`, which does not read a level file. Only "First Pulse" (`test_debug_commands` 582, 712) is pinned.
## Part 2: Controls revealed as introduced, and the phone layout

### What the player gets
- Level 1 shows the board, the wave readout, the Kin tile alone in the tray, and Pulse, Hint, Tutorial, Restart, Menu and Settings. Today it shows about 17 controls.
- Each later level adds what it teaches (the reveal table above). Operators, the gauge, combos and the timer follow the level's data. They are per level, not permanent: Tide is absent on L11, 16 and 17, Kin on L19, and combos show only on L8, 18, 23 and 25.
- The tray never shows an operator the level does not offer. No more dashed "x0" pills for operators the player cannot use. A Kin that is fully placed keeps its honest "x0".
- On a phone the board gets back the room the panel gives up. Our estimate for L1 on the S23 base (384x682) is a panel at about 20% of the height and a cell of about 52 px. Neither figure is measured yet.
- Pulse is one row tall on phones. The pills in a row are one size. The narrow rewind buttons show a word, not "3 of 3" or "■1".
- Status lines use plain words: no "Cascade step 2 of 7" and no "Replay 0:00" on screen.
- On a fresh save the title offers Play and Settings (Quit is already hidden on web and mobile). Level select and the star count appear after the first win. The creator splash stays.
- The title follows Tandem: one big Play button with the next level under it ("Level 3 · Together"), and under that small icon buttons with one word each (Levels, Settings). The stage band and the column stay as they are. (our call, from the owner's reference)

### Decisions
- One pure rule script, `src/systems/hud_reveal.gd` (`HudReveal`), in the style of `TutorialPolicy`. (our call)
- No new level-file key. Remove, Hint, Restart, Rewind and score are keyed by level number in one table. The rest come from data: `operators_available`, `entropy`, `required_combos`, `auto_pulse`. (our call)
- The reveal depends on the level only, not on progress. (our call)
- A Settings row "Show all controls" for returning players. (OWNER)
- Keys of hidden controls still work: X, F5, T and H. No new refusal texts and no new `ActionLog.WHYS` codes. (our call)
- B (rewind) before Rewind is shown still works. The other choice, a refusal with a reason, is ready if wanted. (OWNER)
- Hint and Restart are shown from L1. This keeps the "Tutorial pill next to Hint" rule (spec 15.30) and gives touch players help and a way out on the first levels. Hiding Hint on L1-2 would change that rule and its test. (our call; OWNER may choose to hide Hint)
- Score and stars hidden on L1-2, shown from L3. Stars come from score thresholds, so this decides whether the L1 result screen shows stars the player never saw build. Tie it to the World 1 rewrite. (OWNER)
- The timer shown only on `auto_pulse` levels (L21-25). Planning time is still measured and still reaches the result screen. This needs a spec 15.14 amendment, because spec 15.14 says the HUD shows "Planning 0:12". (OWNER)
  - *Amendment (2026-12-01): superseded.* Every level now has a countdown (main spec 15.36, first run, clean board design Part D), so the countdown on the Pulse button shows on every level unless the player's timer setting is Off.
  - *Amendment (2026-12-17, owner):* partly true again. Levels 1-13 have no countdown (`"auto_pulse": null`) and no Pulse button; the countdown starts on level 14, the countdown step (main spec 15.36 as amended, 15.41).
- Pulse capped at one row and in width on phones. This needs a spec 15.25 amendment: the TABLET PANEL rule says a phone is "laid out exactly as before". (OWNER)
- New controls get no fade-in. The HUD is built with the level's final set before its first frame, and the first minute needs no extra motion. (our call)
- Under reduced motion, the default state (Drifting) carries no "Dr" tag. A unit test records Drifting as the unmarked default. (our call)
- Menu, Restart and Settings are not folded into a popup. They become icon buttons (see "Icon buttons"), which gives phones the room a popup would have. (owner's answer)
- When the play-data question appears stays as it is. (OWNER)

### What changes
- **New: `src/systems/hud_reveal.gd`.** It provides `shown(control, level)`, `shown_controls(level)` and `new_on(level)`. Its ids are the HUD node names (`RemoveButton`, `HintButton`, `RewindButton`, `RewindFirstButton`, `ScoreDisplay`, `PulseTimer` and the rest). It also maps `TutorialData.POINT_TARGETS` (tray, wave, pulse, gauge, score, collectors, hint) to those ids.
- **`src/main/game_board.gd` `_refresh_hud()` (line 3222).** It already calls `set_entropy_visible()`. Add `_hud.apply_reveal(...)`. News of a new control is the level's own cue (see "How the three parts fit together"); `HudReveal` makes no text.
- **`src/ui/hud.gd`.**
  - New `apply_reveal()` sets `visible` and lays out again. `_portrait_rows()` (:1759) and `_portrait_pulse_rows()` (:1934) must measure only shown controls. Strip parts must not hold room for hidden parts.
  - `set_tutorial_available()` (:2721) and `set_mistakes_available()` (:1059) combine with the reveal (AND).
  - Pulse on phones: today `pulse_button` and `_pulse_row` take vertical `SIZE_EXPAND_FILL` on purpose (:1418-1421), and the width cap applies only when `wide` (:2155-2158). Cap the height at `UiStyle.SIZE_BUTTON_PRIMARY` (56) and extend the width cap to phones.
  - The cue layout (`pulse_timer.cue_slot`, CUE LINES) needs a branch for when there is no timer.
- **`src/ui/operator_tray.gd`.** Hide a tile only where the level offers 0 of that operator. The 0.35 alpha stays for locked and placed-out tiles (:249). `compact_width()` (:184) and the "four buttons" sizing (:189) must count visible tiles. Number keys for hidden tiles keep the existing refusal.
- **`src/ui/rewind_control.gd`.** The narrow form shows the word "Rewind" (`REWIND_WORD`, already the accessible name, so the visible label is in the name, WCAG 2.5.3) over its pips. "To wave 1" keeps its words. The "3 of 3" number and the "■1" glyph go.
- **Status words.** `game_board.gd:4505` "Cascade step %d of %d." becomes "Watch the pulse." on screen. The spoken form keeps the step count. `pulse_timer.gd` keeps "Replay %s". The Russian wording follows the glossary in the Russian part.
- **`src/menus/title_screen.gd`.** Hide `_level_select_button` and `_stars_label` on a fresh save. `_on_play()` is unchanged: it already goes to level select only when every level is won.
- **`screens/shots.gd:327`.** Set `root.size = Vector2i(Vector2(_size) * DisplayServer.screen_get_scale())`, because `Main._fit_window()` divides by the screen scale (main.gd:415-416). The portrait-form line keeps `_size` in points. PNGs on retina come out at 2x. Headless runs are unchanged.
- **i18n.** New keys: "Watch the pulse.", the level 1-5 cues, and the Settings row if the owner wants it. Each lands in all six catalogs in the same change.

### Tests and tools affected
- **`test_hud_layout_smoke.gd`.**
  - `ESSENTIAL` and `FIXED` (:224/230; they list ScoreDisplay and PulseTimer) become `HudReveal.shown_controls(level)`. Hidden controls must be checked as not visible.
  - `CUE_CUT` (:197) must be measured again. The levels that gain room are 7, 17 and 19; L21 keeps its timer. `STRIP_FALLBACKS` (:162) must be measured again too, including its ru L7 and L13 cases.
- **New `tests/unit/test_hud_reveal.gd`.**
  - Monotone for everything except tray tiles and ComboGoals, which are per level.
  - L1's set is exact.
  - Every tutorial `"point"` is shown on its level, checked through the map (for example L6 and L18 point at "score").
- **`test_board_smoke.gd`.** `_test_action_log()` runs on level 1 and clicks Remove (:4942-4944). Move it to L2 or later.
- **`test_full_game.gd`.** It presses `LevelSelectButton` on the title (:316, :585). Seed a won level first, or use Play.
- **`test_menus_smoke.gd`.** Its title checks read `LevelSelectButton` (:249, :730, :883), and STAGE_DROPPED changes. `test_title_fit_sweep.gd` changes `EXPECTED` / `VARIANTS`, since the menu has fewer buttons.
- **`test_shell_smoke.gd` (:1000-1020).** It finds RemoveButton on L1 by name. Check whether it asserts visibility.
- **`test_wave_timing_smoke.gd`.** Its stopwatch cases on L1 (:381-620) move to L21 or read WaveClock. The wave indicator stays on every level.
- **`test_rewind_smoke.gd`.** It uses `LEVEL_PLAIN = 5` (:97): it clicks disabled rewind buttons there and asserts no entropy. It holds if Rewind shows on L5, but it is tied to the L5 rewrite.
- **`test_touch_hints_smoke.gd`.** Tray numbers run against the visible tiles.
- **`i18n_pseudo.gd`.** Exit 0 for the new texts.
- **`shots.gd`.** Add `-- --size 384x682 --level 1` to measure the cell and panel figures.
- **The verifier and `hint_player.gd`.** Unaffected: they drive `GameSession` only.

### Risks and open questions
- It is unverified that a control hidden on the web drops out of godot-aria's mirror and out of the Tab order.
- A screen-reader player cannot Tab to a hidden button. The keys and the new-control line are the remedy.
- With Rewind shown from L5, touch players on L1-L3 recover through Restart, and from L4 also through Remove (settled above).
- Most of the S23 findings were seen under reduced motion (`s23_probe.gd` sets it). "Dr" only appears there; players with default settings never see it.
- "Back" was not chosen for the rewind label: it already means screen navigation in three places.
- The recon's "four x0 pills" is partly wrong. One is Kin, fully placed and honest.

### Review notes rejected
- None. All 21 points held when checked in the repo. Point 9 is moot because the label is now "Rewind", not "Back".
## Part 3: Russian text anchored to the story

### What the player gets
- Each operator has one Russian verb that matches what the bead does on the board. Kin сливает (merges). Tide гасит. Its 5+ case «сжимает вдвое», never «делит». Echo копирует, and a big particle «делится» into smaller copies. Prism расщепляет: it splits a particle into colours, like a prism.
- The Pulse button says «Пуск», and every text that tells the player to press it says «Пуск». "Auto-pulse timer" becomes «Автопуск». Today it is «Автоимпульс» in ru and «Автоімпульс» in uk.
- One round is «волна» in ru and uk. Today the HUD says «Волна», but the result screen says «Ход %d», «Очки за ход» and «Идеальный ход».
- The board screen has no jargon: no «Шаг каскада», «показ», «анимация каскада» or «Лоток». This holds for screen-reader text too.
- World 1's new captions are written as plain commands from the start (see the World 1 part). The new English is written first, then translated.
- Ukrainian gets the same fixes. It is a near copy of the Russian and has the same faults.

### Decisions
- Fix ru and uk values by hand. Keep the English keys, except where the English itself misleads ("halves", "excited"). (our call)
- Keep English "turn". Rename nothing in English for the round sense. ru.json has 97 lines with "turn", and about 20 of them mean "rotate". A rename touches every catalog and many tests for no gain in English. (our call)
- Russian «Пуск» is the button and the verb. The level 1 name follows the final English name of the rewritten level. Today it is "First Pulse" = «Первый импульс». (our call)
- State names: fix only the ru/uk values (Быстрая/Бс, Расщеплённая/Рщ). Leave the English `PARTICLE_STATE_*` tables alone. (our call)
- Plural piece names stay plural («Barriers уничтожают»). This follows the ru `_glossary` rule «латиницей, без склонения». `test_story_names_survive_translation` does not change. (our call)
- **No piece-name gloss (owner).** Emitter, Observer and Barrier stay in English with no gloss, as in every language. The look carries the meaning (A.10, "Mostly wordless").
- World headings: «Отклик»/«Відгук» (Feedback) and «Отлив»/«Відплив» (Undertow) miss the A.5 image. The candidates are «Отзвук» or «Обратная связь», and «Омут» or «Подводное течение». (OWNER, with the native speaker)
- Stamina stays «выносливость». Recon's «заряд» was rejected on verification. (our call)
- Draw no state letter for Drifting, the default state, in any language. (our call)

**Glossary**

| Concept | English | Current ru | Proposed ru | Why |
|---|---|---|---|---|
| Kin | merges / adds up | сливает, складывает, «Сбор» | сливает / слияние | «сбор» means an Observer collecting |
| Tide 1-2 | shatters | раскалывает | keep | fine |
| Tide 3-4 | refines | очищает | keep | fine |
| Tide 5+ | halves | делит пополам | сжимает вдвое | one particle at ceil(d/2) (`subtractor.gd:11`); «делит» suggests two |
| Echo, big particle | split (L13) | делить / деление | делит на копии | real split, density shared out (`multiplier.gd:4-11`); deliberately the only «делит» |
| Echo copies | excited | возбуждённые | быстрые | reads as sexual; the rule is 2 cells per step |
| Prism | breaks / fragments | разбивает, дробит, осколки | расщепляет | odd outputs change type (`divider.gd:4-11`); «осколки» sounds like Tide |
| State | Excited / Fragmented | Возбуждённая (Вз) / Раздробленная | Быстрая (Бс) / Расщеплённая (Рщ) | follows the verbs |
| Round | wave / turn | Волна / Ход | волна | one word |
| Action | pulse | импульс, запуск | Пуск / «нажмите Пуск» | one word for one control |
| Status | Cascade step %d of %d. | Шаг каскада | Шаг %d из %d. | jargon |
| Replay family | Replay %s / Replay running. / Replay / Skip the cascade animation / Watch the pulse. (new) | Показ / Идёт показ хода / Повтор / анимацию каскада | Полёт %s / Идёт полёт волны / Повтор / Пропустить полёт частиц / Смотрите на волну. | one word, no «каскад» (native speaker confirms «Полёт») |
| Tray | Operator tray | Лоток операторов | Панель операторов | «лоток» reads as a litter tray |

### What changes
- `locale/ru.json` and `locale/uk.json` get hand edits to their values. `i18n_extract.gd -- --todo` lists only missing keys, so it does not cover these. The edits:
  - the glossary rows above
  - «Ход %d», «Очки за ход», «Идеальный ход/ходы» → волна forms
  - «Автоимпульс» → «Автопуск»
  - the `_glossary` comment brought up to date: `"planning / replay": "план / показ"`, `"split (Echo, big particle)"`, the Prism verb, and the unused перегрузка/стазис
- English source, where the ambiguity starts:
  - `world_3/level_12.json:6` ("excited")
  - `world_3/level_13.json:6,10` ("halves")
  - `world_4/level_19.json:7` ("halves")

  World 1 has neither word. Each changed key goes stale in all six catalogs. Follow these steps:
  1. Run `--todo CODE` for nl, he, ru, pl, uk and rm.
  2. Translate each file against the glossary and merge it.
  3. Run `--prune`.
  4. Check that no catalog lost a translation.

  This also fixes pl («dzieli na pół») and he («חוצה») for Tide, and the literal "excited" in pl, nl, rm and he.
- `src/particles/particle.gd:535`: skip `sub_label` for Drifting only. Keep `GameTypes.state_abbreviation()` for the wireframe (`particle.gd:922`), `particle_data.gd:107` and the debug commands.
- The 64 confirmed issues fall into five groups:

  | Group | Count | Examples |
  |---|---|---|
  | Wrong mechanic | 6 | Tide «делит», the gauge «опустошает» |
  | Level 1 noun calques | 8 | replaced by the World 1 rewrite, not edited |
  | Inconsistent terms | about 16 | the operator verbs, Пуск/импульс, ход/волна, лоток |
  | Name leaks and glosses | 5 | |
  | Bookish or ungrammatical | about 29 | |

  Groups 1-3 go through the glossary. Group 5 goes to the native speaker.
- Recon corrections:
  - «Идеальный ход» and «очки за ход» are faithful translations of English "turn". They are fixed in ru/uk only.
  - The two recon passes disagree on «опустошает шкалу». The native speaker decides.
  - `OLD_STORY_WORDS` does not scan `locale/`, so «стена» in a gloss is safe.
- Every catalog keeps `"_status": "draft ..."` until a native speaker reads ru and uk in the game. The owner finds that reader (OWNER).
- About «Др»: `game_board.gd:4450` sets `static_labels = _reduced()`. `shots.gd:309` and the S23 probe both turn on reduced motion. So the letter shows only to reduced-motion players, and every S23 probe picture is a reduced-motion view.
- Tooling: `main.gd:415` divides by `screen_get_scale`, while `shots.gd` sets `root.size` in points. Multiply by the screen scale in `shots.gd`.

### Tests and tools affected
- `test_i18n` checks completeness, tokens and `|` parts. Every stale or new key must land in all six catalogs. `test_story_names_survive_translation` is unchanged, and a gloss keeps the name, so it passes.
- `test_tutorial` and `test_display_names` apply to the L12, L13 and L19 English edits.
- `test_wave_timing_smoke.gd:416` asserts "Replay 0:01". It is safe, because the English stays. No test asserts "Cascade step".
- `test_hud_layout_smoke` checks that tutorial steps fit at 960x540 at font scale 1.0 and 2.0. Russian imperatives and any gloss are longer than the English. `STRIP_FALLBACKS` may grow.
- `test_language_smoke` checks the language picker, the Russian round trip and the reloads.
- Run `i18n_pseudo.gd`, with `-- --rtl`, `-- --size 960x540` and `-- --size 390x664`. Longer spoken text also lengthens `accessibility_name` and announcements.
- Run `screens/shots.gd -- --lang ru --size 384x682 --touch` and the same with `--lang uk`, after the retina fix. Add one pass with reduced motion off to see the normal bead.

### Risks and open questions
- Without a native reader, Russian stays "draft". Who reads it, and by when? (OWNER)
- uk is in scope only for the faults it shares with ru. A full Ukrainian review needs its own reader.
- «Полёт» for the replay is unconfirmed. If the reader rejects it, the whole replay family changes together.

### Review notes rejected
- "L1 names no piece": wrong. `level_01.json:6` (intro) names the Emitter, and `:7` (hint) names the Observer and the Emitter. Only the captions name none.
## Owner decisions this design needs

Answered already: tutorial auto-open stopped, no Russian gloss, no popup (icon buttons instead). Still open, most important first:

1. **Pacing in place or with more levels.** Recommended: keep 25 levels, one new limit per level in World 1, one-sentence intros everywhere (see "Pacing"). The alternative is 30 levels with World 1 at 10, which is a release of its own.
2. Pulse as "▶ Pulse" (▶ alone on narrow phones), or the word only.
3. Score and stars hidden on levels 1-2 (they appear on level 3, where adding up earns them).
4. The timer shown only on timed levels (21-25); planning time is still measured (spec 15.14).
5. Pulse one row tall on phones (spec 15.25).
6. A Settings row "Show all controls" for returning players.
7. Old stars and best scores on levels 1-5: kept or reset.
8. Who reads the Russian (and Ukrainian) in the game, and the two world headings (Feedback, Undertow).
9. When the play-data question appears (unchanged unless the owner says otherwise).

## Left to the builder

- Exact boards, counts and star thresholds of levels 1-5, within part 1's targets, proven by `verify_levels.gd` and `hint_player.gd`.
- Exact pixel sizes on phones, measured with `shots.gd -- --size 384x682` after the retina fix.
- The order of work, as long as the Russian glossary is settled before World 1's texts are translated.
