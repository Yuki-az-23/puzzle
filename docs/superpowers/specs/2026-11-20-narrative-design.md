# Equilibrium: Story and Narrative Design

Date: 2026-11-20. Status: Phase 1 (the names) approved and built as spec section **15.27** of
`2026-05-14-operator-matrix-design.md`; Phases 2-5 are not built. Where it disagrees with 15.20 (display
names) it overrides it; every override is listed in A.13.

This document has two parts. **Part A** is the story bible: what the story is,
who is in it, how it is told and what it must never do. **Part B** is the build:
four phases, story first, each precise enough to plan and implement on its own.

Source: a brainstorm with the creator on 2026-11-19/20 that replaced an earlier
designer handoff (solarpunk night sanctuary, hex grid, Guilt/Grief entities,
Chaos/Order villains harvesting "Solus"). Decisions are the creator's unless
marked **[call]**, which marks a builder's call that the creator can overturn.

---

## Part A. The story

### A.1 Intent

Equilibrium is a puzzle about holding the middle: all order loses, all chaos
loses, only balance wins. The story makes that rule personal. It is a **mirror**,
not a plot: sparse and open, so each player reads their own guilt and grief into
it. In the creator's words:

> The action and the effects speak, not the written word. Sight and sound tell
> the story; the word is only the cue of the complex paths we go through, each in
> our own subjective way, alone in our safe-haven mind, without really coming
> across another reality or being.

Success: a player finishes a world, reaches a rest, and feels recognised without
being told what to feel. Nobody needs to read a sentence to follow it.

### A.2 Premise

- **The figure.** The protagonist is the small person under a blanket, wearing
  large headphones, eyes closed, from the creator splash
  (`src/ui/blanket_illustration.gd`). They have no name, no gender, no age and
  no history. Text refers to them as "the figure", never with a pronoun; spoken
  descriptions do the same.
- **The sanctuary.** What the figure sees with their eyes closed: a garden-like
  place of growth, water and soft light. It is out of reach of other people
  because it is inside the figure. It is one place that changes through the
  game; it is never a map of regions.
- **Solitude.** No other being ever enters the sanctuary. There are no
  villains, guides, companions or voices. Guilt and Grief are parts of the
  figure, not visitors.
- **The board.** Each level is the figure tending the sanctuary: the pulses,
  the operators and the gauge are the inner work, shown as play.

### A.3 Cast

**Guilt and Grief**, the two parts of the figure that pull on the balance.

| | Guilt | Grief |
|---|---|---|
| Pulls toward **[call]** | Basis: order, rigidity, control, "I should have" | Overlord: chaos, overflow, the uncontained |
| Watercolour | a cool blue wash | a warm amber wash |
| Motion | holds still, edges barely move | flows, edges drift and pool |
| Never | a face, a mouth, words, a body that could be a person | the same |

They are slowly revealed (A.6). They are not enemies: the middle of the gauge,
Equilibrium, is the place where both are allowed to be. In World 5 they help.

**The weather**: Chaos and Order as impersonal forces around the sanctuary.

- **Storm**, the weather of chaos. What a loss at Overlord looks like.
- **Frost**, the weather of order. What a loss at Basis looks like.
- They have no faces, no motive, no voice and no names beyond the words storm
  and frost. Basis and Overlord stay states of the board, never characters
  (15.20 rule kept). The weather is the reason levels get harder: it presses on
  the sanctuary, and nobody is to blame.

### A.4 Solus

Solus is the **sanctuary's light**: its life force, seen as soft growth and
glow. Balanced play raises it; it never falls below what the player has earned
**[call]** (a loss dims the scene for that moment only, it does not take light
away). It is the game-long measure of healing, it is saved, and it is what the
"new day" keeps (A.8). It is shown, never counted: no number, no bar on the
board. Its spoken form is a short phrase in the rest screen's description
("The sanctuary is brighter than before.").

How Solus is earned **[call]**: on day 1, each level's first win adds one step
and each world's rest adds the world's stage; stars do not affect it, so a
player who just gets through still heals. Solus is full after the final rest and
stays full on every new day (A.8). Where the sanctuary is seen **[call]**: on
rest screens only, in phases 2-3. Showing it in the board backdrop is a possible
addition to the paper look (Phase 5), not promised.

### A.5 The arc: grief stages, veiled

The five worlds follow the five stages of grief. The stage names are **never
written** anywhere the player can read or hear. Each world's heading is a wave
word that only hints at it, and each world's mechanics already act it out.

| World | Teaches | Stage (never written) | Heading | Why it fits |
|---|---|---|---|---|
| 1 | Kin, which gathers | Denial | **Hum** | holding everything together, piling it up |
| 2 | Tide, which cuts | Anger | **Surge** | the gauge and chaos arrive here (level 7) |
| 3 | Echo, which copies | Bargaining | **Feedback** | the "if only" that copies itself and raises chaos |
| 4 | Prism, which splits | Depression | **Undertow** | breaking into pieces, colours shifting, both ends close ("Hot and Cold") |
| 5 | all four | Acceptance | **Stillness** | holding Equilibrium, then rest |

The arc is **a cycle, then rest**. There is no final victory over Guilt or
Grief; balance has to be found again each time. The creator's rule: *whoever
loses plays again, whoever wins goes to rest.*

### A.6 Rest stops and the slow reveal

Rest comes **after each finished world**, not after every level. Within a world
levels flow on as today.

A rest is a quiet screen: the figure under the blanket, the sanctuary behind
them at its new stage, Guilt and Grief one step more formed, a soft piano loop
moving between C major and F major. No dialogue. At most one cue word, the
world's heading, shown once and fading. The player leaves when they choose; the
rest never times out.

The reveal, one step per rest **[call]**:

| After | The sanctuary | Guilt and Grief |
|---|---|---|
| World 1 (Hum) | first green, a still pool | a tint only: blue on one side of the scene, amber on the other |
| World 2 (Surge) | water moves, first light | a sound: each has its own soft tone in the piano loop |
| World 3 (Feedback) | growth repeats, ripples | silhouettes: two washes with a shape, at the edges |
| World 4 (Undertow) | deep water, broken light gathering again | a gesture: each moves once, toward the figure |
| World 5 (Stillness) | full light, everything in balance | they sit beside the figure, one on each side |

During play, Guilt and Grief are felt only through the gauge in worlds 1-4 (the
two pulls of the needle). In World 5 their washes appear faintly at the board's
two gauge ends **[call]**, so the player plays with them, not against them.

### A.7 Losing

A loss at Overlord: a storm passes over the board. A loss at Basis: frost forms
and thaws. The board dims a little for that moment (the sanctuary itself is only
seen in rests, **[call]**); then the player plays again. **No words at all**:
the end-of-level flash word ("OVERLORD" / "BASIS") is removed, and so is
"Level failed." in the spoken line. A screen reader hears a plain description
of the weather instead: "A storm passes over the board." / "Frost settles over
the board." Nothing names a fault and no alarm sounds. The result screen's
"What went wrong" keeps its job (practical advice) in blame-free wording.

### A.8 The ending, the new day, and waking

**The final rest.** After level 25 there is no "you won". The board
crystallises as today (`crystal_field.gd` finale), then the final rest opens:
Stillness, the figure with Guilt and Grief beside them in full light. "Equilibrium
holds." stays as the one sentence; the "Thank you for playing" paragraph goes.
From the final rest the player begins **a new day**.

**The new days.** The sanctuary keeps **full light**: on day 2 and after, every
rest shows its full stage and Guilt and Grief stay beside the figure. The game
gets harder: **shorter timers**. Every level already has a wave countdown on
day 1 (main spec 15.36), so the new days do not bring the timer; they shorten
it **[owner decided 2026-12-01, item 12: Day N multiplies the day-1 table (the
level's own `plan_seconds`) by 0.85^(N-1), floor 30 s]**. Examples at the
Standard setting: level 1 (60 s) on day 2 is about 51 s; level 21 (90 s) on day
2 is about 76 s; level 16 (45 s) on day 5 would be about 23 s, so it sits at the
30 s floor. Rounding to whole seconds is left to Phase 4's builder
(`new_day.gd`). The player's "Auto-pulse timer" setting is still honoured on
top (Long x2, Very long x4), including Off, because accessibility settings
outrank difficulty.
*Amendment (2026-12-17, owner): only levels with a countdown.* Since the
first world (main spec 15.41) levels 1-13 have no countdown (`"auto_pulse":
null`): level 1, the first stretch 2-10 and the waves step 11-13. The new days
shorten only the levels that have one, from level 14 (the countdown step) on;
1-13 stay without a timer on every day, and a new day never adds one. The
level numbers in the examples above are the 25-level ones (level 1 stays 1;
old 16 and 21 are now 51 and 60).

**The white.** The more the player plays on new days, the brighter the light
becomes, until it is all white. A white veil rises over the whole game: board,
HUD, buttons. **[call: the white is one step per level won on a new day;
`WHITE_LEVELS = 25` steps to full white, so one full new day; tunable.]** While
the player can still play, the veil is capped **[call: 90% normally, 60% in high
contrast]** and rises only between levels, never during a turn. Screen-reader
texts never change, so the game stays playable by ear. Reduced motion: the veil
steps, it never shimmers.

**Waking.** When the white is full, the figure wakes up. The sanctuary was
inside their closed eyes; the white is their eyes opening; what they see is the
screen that lit them under the blanket. The screen fades to full white over
several seconds (no flash), then to a terminal: a blinking cursor, the sound of
an old dial-up modem (synthesised), and the words typed out:

```
hello world...
what is your email, player?
```

The email goes to the database. Then **[call]**: "what should the board call
you?" (a display name, 1-24 characters, optional) and the board: **time to the
white**, the player's total playing time from day 1's first level to the
white, shown as the top 10 and the player's own place. The email is never shown
anywhere; the board shows display names only (or "player" with a number).

**One way, final.** After the terminal, the game stays on its ending screen
until progress is reset. **[call, for A.11 and privacy]** Settings stays
reachable from the ending screen (Escape), because Reset progress, "Delete my
play data" and the accessibility settings must always work. Closing the game
always works.

Held in reserve **[call]**: *Truth* and *Beauty*, the names physicists nearly
gave the top and bottom quarks, as a hidden fifth light in a later version. Not
built in any phase below.

### A.9 Names

All new names are **display names only**, exactly like 15.20: internal ids,
enums, level-file keys and values, save keys and debug commands keep the working
names (`red`, `source`, `collector`, `wall`, world numbers).

**Particles.** The four colours are wave words. Prism's colour cycle
(red → blue → green → yellow → red) becomes the life of a note: it strikes,
finds its pitch, rings, fades, and is struck again.

| Colour (internal) | Display name | Letter in wireframe mode |
|---|---|---|
| red | **Amplitude** | A |
| blue | **Frequency** | F |
| green | **Resonance** | R |
| yellow | **Decay** | D |

**Board pieces.**

| Internal | Display name | Why |
|---|---|---|
| source | **Emitter** | where a feeling comes from |
| collector | **Observer** | observing settles a quantum state: the feeling is acknowledged |
| wall | **Barrier** | |

**Worlds.** Hum, Surge, Feedback, Undertow, Stillness (A.5). World 5 is no
longer named Equilibrium; Equilibrium stays the gauge band and the title.

**Translation.** Particle and board-piece names are proper names: they stay
English in all six languages, like Kin, Tide, Echo and Prism. World headings
are moods and **are translated**.

**Rewording [call].** "green band" becomes "Equilibrium zone" (the name the game already uses), so the
gauge's band is not confused with the Resonance particle.

Unchanged: Kin [+], Tide [-], Echo [*], Prism [/], Basis, Overlord, Equilibrium,
the title and its subtitle "Quantum Equilibrium State of Notion".

### A.10 How the story is told

- **Mostly wordless.** The board, the backdrop, the music, the sanctuary's
  light and the two presences carry the story.
- **Words are cues**: 1 to 6 words, never an explanation of a feeling, never a
  name of a stage. The places they may appear: a world heading, a rest's single
  cue word, the content note, the ending line, and the waking terminal (A.8).
  "hello world..." stays English in every language (a programmer's first
  words); the terminal's questions are translated.
- **Screen readers.** Every visual beat has a spoken description, written as
  plainly as the picture: what is seen, not what it means ("Two soft washes of
  colour, blue and amber, sit on either side of the figure."). Same no-pronoun
  rule for the figure.
- **Six languages.** Every cue goes through `I18n`, one key per whole sentence,
  translated in the same change (rules in CLAUDE.md, Languages).
- **Sound** stays synthesised (`audio_synth.gd`): no audio files. The rest loop
  is soft piano, C major and F major, built like the existing layers.

### A.11 Safety

These rules outrank every other part of this document.

1. **No death shown.** No death, body, illness, accident or specific loss is
   ever depicted, named or implied. The cause of the grief is always blank.
2. **No blame.** Losing never says the player failed someone. Storm and frost
   are weather, not punishment. No text says "your fault", "should", "failed
   them".
3. **Always a way out.** Rest and the menu are always one press away. No heavy
   moment has a timer: the new days' countdowns run only on the board, never
   in a rest, the white transition or the terminal; a rest never times out;
   the story never blocks quitting or Settings.
5. **The email is a choice.** The terminal's question can be left empty
   (Enter or Escape goes on without it). The email is stored like a sign-up
   contact (hashed token, never shown, removed by "Delete my play data"), sent
   only on the web, and never shown on the board. Spec 15.21's consent rules
   apply: typing it is the consent, and the terminal says in one line what it
   is for ("Only to tell you your place. Never shown.").
4. **Content note first.** The creator splash says, gently, before any story,
   that the game touches on grief and guilt. Proposed text **[call]**:
   "This game gently touches on grief and guilt."

The game's existing rules for photosensitivity, reduced motion and high contrast
apply to every new effect (no flashes; storm and frost are slow).

### A.12 Anti-goals

The story fails, even if it works technically, if it:

- reads as dystopian, militarised or alarming (also a standing brief: nothing
  like the 2002 film Equilibrium);
- has villains, a narrator, dialogue or another being in the sanctuary (the
  waking terminal is outside the sanctuary, after it ends, and is the one
  place the game addresses the player);
- explains or names feelings, or tells the player what they should feel;
- shows or names a loss (A.11);
- makes losing feel like failure toward someone;
- turns Solus into a score or a currency.

### A.13 Overrides of earlier sections

| Section | Was | Now |
|---|---|---|
| 15.20 | World names Accumulation, Resolution, Resonance, Refraction, Equilibrium | Hum, Surge, Feedback, Undertow, Stillness; world 5 is no longer `Names.EQUILIBRIUM` |
| 15.20 | Particle colours shown as Red, Blue, Green, Yellow | Amplitude, Frequency, Resonance, Decay (proper names) |
| 15.20 | Sources, collectors, walls | Emitter, Observer, Barrier (proper names) |
| 4.1 | Particle colours are unnamed "concept domains" | named as above |
| Visual style spec, open question "light theme" | open; paper direction "Drafting Table" turned down | warm paper by day is chosen (Phase 5) |
| 15.20 Basis/Overlord never characters | kept | kept: they become weather, still not characters |
| Board end flash | "OVERLORD" / "BASIS" flash word, spoken "Level failed." | no words; spoken weather description (A.7) |
| 15.12 / 15.14 / 15.36 auto-pulse | every level on day 1 (15.36, 2026-12-01; only levels 21-25 before); since 2026-12-17 every level from 14 (15.41) | shorter each new day: the day-1 seconds x 0.85^(N-1), floor 30 s, on the levels that have a countdown (A.8) |
| 15.21 play data | no personal data in the game | an optional email at the waking terminal, stored as a sign-up contact (A.11.5) |
| Level 25 result | "Thank you for playing" paragraph, Retry as main button | final rest, then new days; after the white, a one-way ending screen |
| A.11 earlier draft "content note" | four safety rules | five (the email rule added) |

---

## Part B. The build

Order (creator's choice): **story first**. Phase 1 → 2 → 3 → 4 → 5, the look
last. Each phase is planned, built, tested and merged on its own; each leaves
the game shippable.

**Base and layout [call].** Another line of work, the portrait layout
(`2026-11-19-portrait-layout-design.md`, branch `portrait-layout`), is in
progress in the same folder. Story work branches from `master` after portrait
has merged, and every new or changed screen (splash, rest, ending terminal)
must fit the portrait sizes the splash smoke test already checks (390x664,
360x560, 430x740, 768x1024) as well as 1280x720 and 960x540.

**Builder-check calls.** A review of this spec raised six questions. The
creator answered two (the new days and the white, A.8; no words on a loss,
A.7). The other four are builder's calls, recorded where they apply: the
sanctuary is seen on rests only (A.4); "they help" in World 5 is visual only,
with no rule change (Phase 3); existing players are migrated (Phase 2); the
base branch and portrait fit (above).

### Phase 1. Names and the content note

**Scope.** A.9 and A.11 rule 4.

- `src/systems/names.gd`: add `PARTICLES` (Amplitude, Frequency, Resonance,
  Decay, indexed by `GameTypes.ParticleType`), `particle(type)`,
  `particle_letter(type)`, `particle_phrase(type)` (shape phrases such as
  "Amplitude circle": one catalog key per type, since the name is a proper name
  and only the shape word translates), `EMITTER`, `OBSERVER`, `BARRIER` and
  their plurals, `WORLDS` (Hum…Stillness, translated through `I18n.t(Names.WORLDS[i])`).
  Update its `##` header.
- `src/systems/game_types.gd:154-169, 345-457`: the player-facing helpers
  (`particle_type_name`, `_word`, `_phrase`, `_letter`, `describe_particle`)
  read from `Names`. `PARTICLE_TYPE_KEYS` stay ids only.
- `src/levels/level_manager.gd:27`: `WORLD_NAMES` references `Names.WORLDS`.
- Player strings naming sources, collectors, walls or colours: `grid_cell.gd`,
  `grid_manager.gd:201-205`, `game_board.gd:2251-2255, 4012`, `hud.gd`,
  `wave_preview.gd`, `wave_indicator.gd`, `tutorial_player.gd`,
  `attempt_analysis.gd`, `level_complete.gd`, `missed_pattern.gd`,
  `hint_planner.gd`, `tutorial_demo.gd`, `game_session.gd:309`. Names come in
  through `%s` from `Names`, never typed.
- Level files: every `name`, `intro`, `hint`, `caption`, `caption_touch` that
  names a colour, a piece or the green band (about 20 files; level 17 "Colour
  Shift" is rewritten, including its name). Caption tags (`[red:…]`,
  `[collector:…]`) stay; only their words change.
- Catalogs: about 100 keys in each of nl, he, ru, pl, rm via
  `i18n_extract.gd -- --todo CODE`, then `--prune`.
- `src/debug/debug_overlay.gd:660`: rename the node "Feedback" (e.g.
  "FeedbackLabel") and its lookups in `tests/ui/test_debug_smoke.gd`.
- Content note on `src/menus/creator_splash.gd` (new line or label; update
  `spoken_text()` and its catalogs). The splash must still fit every size in
  `test_splash_smoke.gd`; if the drawing can no longer be 280 px at 1280x720,
  that test's expectation changes with a note why.
- `docs/landing/index.html:264, 267`: Emitter and Observer.
- CLAUDE.md: the "Proper names stay" bullet and the Overview's names line.

**Tests.** `test_display_names.gd`: new names, with their plurals, in
`DISPLAY_NAMES` (the piece words count in any case); one narrow list
`OLD_STORY_WORDS` for the old colour and cell words (player text only; ids,
tags and debug exempt). Update `test_autoloads.gd:36-40`,
`smoke_autoloads.gd:144`, `test_i18n.gd:187-220` (letters A/F/R/D),
`test_game_types.gd`, `test_attempt_analysis.gd`, `test_board_visuals.gd`,
`test_tutorial.gd`, `test_missed_pattern.gd`, `test_board_smoke.gd`
("Observers:"), `tests/i18n_pseudo.gd` allowed words.

**Accept when** the unit tests, `verify_levels.gd`, `hint_player.gd`,
`i18n_extract.gd` (0/0/0), `i18n_pseudo.gd` (plain, `--rtl`, `--size 960x540`),
the splash, board, menus and HUD-layout smoke tests and `screens/shots.gd` at
both sizes all pass, and no player text says red, blue, green, yellow, source,
collector or wall.

### Phase 2. Rest stops, Solus and the ending

**Scope.** A.4, A.6 (without the presences' drawing), A.8.

- New screen `&"rest"` in `src/main/main.gd` (`SCREEN_*`, `SCREEN_SCENES`,
  `BACK_TARGETS`, header params `{world: int, final: bool}`). Built in code like
  the other menus; `setup(params)`; `reload_params()` and
  `focus_language_picker()` for language changes.
- Route: `level_complete.gd` `_on_next()` goes to `&"rest"` when the won level
  is its world's last (`GameTypes.world_of`, `LEVELS_PER_WORLD`) and that
  world's rest has not been seen in this run of the cycle; Continue there goes
  to the next world's first level. After level 25 the result screen's main
  button is "Rest" (replacing Retry as main) and opens the final rest.
- Level select gets a way back to any seen rest **[call]** (a small rest mark
  beside each finished world heading), so rest is always reachable (A.11.3).
- `SaveManager` section `story`: `rest_seen_<w>`, `solus` (int steps), `day`
  (1 until the first new day). `reset_progress()` clears it. On day 2 and
  later the rests stay seen and keep their full stage; a world's rest is shown
  again after its last level is won on each new day.
- Existing players **[call]**: a one-time migration when a save without a
  `story` section loads: every world whose five levels have a star counts as
  rested (reachable from level select, not shown again), Solus is computed
  from the levels already won, and a player who already won level 25 can open
  the final rest from level select and begin a new day from it.
- Music: a separate rest layer list in `audio_synth.gd` (not `MUSIC_LAYERS`,
  whose count is tested), a soft piano voice, C and F partners of equal length;
  `AudioManager` gets a rest mode that crossfades the game bed out and the rest
  loop in.
- The rest screen: the blanket figure (reuse `blanket_illustration.gd`), the
  sanctuary drawn in code per stage (`src/ui/sanctuary_scene.gd`, pure drawing
  from `stage` and `solus`), the one cue word, Continue (Confirm/Escape both
  continue), and in the final rest "A new day".
- Ending: `level_complete.gd:996-1005` keeps "Equilibrium holds." and drops the
  thank-you paragraph; "A new day" increments `day` and opens level 1.
- Add the screen to `screens/shots.gd` and `tests/i18n_pseudo.gd` states; new
  smoke test `tests/ui/test_rest_smoke.gd` (routing, fit at 1280x720 and
  960x540, font scales, contrast, reduced motion, language reload).

**Accept when** winning level 5 opens the Hum rest, its Continue opens level 6,
level select reopens it, Reset progress clears it, level 25 ends in the final
rest, and all Phase 1 suites still pass.

### Phase 3. Guilt, Grief and the weather

**Scope.** A.3, A.6's reveal column, A.7.

- `src/ui/presence_wash.gd`: one watercolour wash drawn in code (layered soft
  polygons, deterministic noise from a fixed hash, like the splash drawing),
  parameters `hue` (Guilt / Grief), `stage` 0-5 (tint, sound, silhouette,
  gesture, beside), `motion` (still / flowing). On the rest screen per A.6.
- Each presence's tone in the rest loop from stage 2.
- World 5 board: faint washes at the gauge's two ends. Visual only **[call]**:
  no rule, level or solution changes.
- Loss words (A.7): remove the end flash word on a loss and "Level failed."
  from the spoken line in `game_board.gd` (~3975-3993); add the spoken weather
  descriptions; check `level_complete.gd` and `attempt_analysis.gd` texts for
  blame words; catalogs in all five languages. "LEVEL COMPLETE" and the
  "EQUILIBRIUM" flash on a win stay.
- Weather on the board: storm (Overlord loss) and frost (Basis loss) replace the
  overload flash and stasis grey-out at `game_board.gd:3982-3993`, slow (no
  flash, at least 0.6 s fades), strengths from `EntropyMood.chaos_amount` /
  `order_amount`. Reduced motion: a still image; high contrast: line only.
- New colour roles are tokens in `UiStyle` with `CONTRAST_PAIRS` where they are
  edges; presences must keep the ΔE distance from particle colours that
  `test_ui_style.gd` demands of accents.

**Accept when** each rest shows its stage, losses show weather with no flash
(reduced motion and high contrast checked), no loss says "failed" or flashes a
word, and all earlier suites pass.

### Phase 4. New days, the white, and waking

**Scope.** A.8 from "The new days" on, A.11.5.

- New days: `story.day` increments from the final rest. A pure
  `src/systems/new_day.gd` gives each level's auto-pulse seconds for a day
  (the level's own day-1 `plan_seconds` x 0.85^(N-1) on day N, floor 30 s,
  rounded to whole seconds here) and the white step; `WavePacer` /
  `WaveClock` take the auto-pulse from it when `day >= 2` (every level from
  14 has its own day-1 countdown, main spec 15.36 as amended 2026-12-17;
  1-13 have none and stay without one); the player's timer setting still
  applies.
- The white: `story.white` (0-25 steps), +1 per level won on a day ≥ 2. A veil
  `src/ui/white_veil.gd` that Main keeps above every screen (not in the
  board), alpha from the step, capped 0.9 (0.6 in high contrast) until full,
  changed only between levels. Its colour is a `UiStyle` token. Contrast tests
  treat it as a deliberate exception (documented in `test_ui_style.gd`).
- Play time: total seconds of planning and replay (from the existing `timing`)
  summed per level attempt from day 1, kept in `story.play_seconds`.
- Waking: when the white is full after a level, the board's result goes to a
  new screen `&"waking"` instead of the result screen: a 6 s fade to full
  white, then the terminal (monospace, JetBrains Mono; blinking cursor off
  under reduced motion), the typed lines (instant under reduced motion), the
  modem sound (`audio_synth.gd`, a synthesised handshake: dial tones, carrier,
  noise bursts at moderate volume, skippable, off when sound is off), a
  `LineEdit` for the email, then the display name, then the board.
- Server (`services/equilibrium-api`): the email goes through the existing
  `POST /signup` (contact) and `POST /testers/link`; a new migration
  `003_leaderboard.sql` (tester_id, display_name, seconds, build, created_at)
  and routes `POST /leaderboard` (edge secret; one entry per tester, best
  time kept) and `GET /leaderboard?around=<tester_id>` (top 10 + own place;
  display names only); `DELETE /testers/:id` also deletes the entry. Worker
  (`deploy/site`) forwards them like the other `/api/*` routes. Tests in
  vitest + pg-mem.
- Game side: `PlayTelemetry` (`src/systems/play_telemetry.gd`) gains the
  submit and fetch calls through its `Platform` (tests use the recorder; no
  test sends anything). Off the web, the terminal shows the player's own time
  only and asks no email.
- One-way ending: once waking has played, `story.awake = true`; Main starts
  every launch on the ending screen (after the splash) until Reset progress;
  Escape opens Settings from it.
- Smoke test `tests/ui/test_waking_smoke.gd`: day progression with injected
  saves, veil steps and caps, routing to waking, terminal by keyboard, empty
  email path, reduced motion, fit at every size, the locked start.

**Accept when** a save forced to day 2 shows timers, the veil rises per win and
caps, the 25th win opens waking, an empty email still reaches the board, the
API tests pass, "Delete my play data" removes the entry, and all earlier
suites pass.

### Phase 5. Warm paper by day

**Scope.** The look: off-white canvas (#F7F6F3, #E3E2DF), paper grain, ink,
watercolour; golden-hour warmth in balance, gentle dimming out of balance, never
red alarms.

- `src/ui/ui_style.gd`: a paper token table that passes every `CONTRAST_PAIRS`
  entry in all colour-blind modes; decide whether paper replaces the dark table
  or becomes the default with dark kept as a setting (decide in this phase's
  plan, with the creator).
- New particle colours in `GameTypes.PARTICLE_COLORS*` (today's yellow is
  1.70:1 and green 2.02:1 on paper), still ΔE-distinct under every vision mode.
- `src/ui/entropy_backdrop.gd`: shader rewritten to darken onto paper (ink)
  instead of adding light.
- Glow and scanlines replaced by grain; the splash figure's scan lines become
  ink lines.
- `test_ui_style.gd`: loops over the new table; the high-contrast test's fixed
  values revisited.
- Update the visual style spec (`2026-11-17-visual-style-design.md`) and close
  its light-theme question.

**Accept when** every fit, screenshot and contrast suite passes in the new look.

### Roadmap (not planned)

- Hex grid: new directions, simulation and all 25 levels.
- A 3D field, possibly for VR.
- Truth and Beauty, the hidden fifth light (A.8).
