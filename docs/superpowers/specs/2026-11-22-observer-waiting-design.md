# Waiting Observers — design

Date: 2026-11-22. Status: approved and built on master (8a43087, review fixes c2bcd4a); written into the main spec
as section **15.29** of `2026-05-14-operator-matrix-design.md`.
Branch / worktree: `observer-waiting` (`.claude/worktrees/observer-waiting`).

## 1. Intent and the why

The owner brought a brief on cleaner wrasse fish (Bshary's studies): they
serve passing clients before resident ones, prefer clients that have not been
cleaned for a long time, remember past visits, and pass the mirror test. Of
the ideas that brief suggests for the board, the owner chose one feeling for
the player: **care for whoever has waited longest**.

Today an Observer is static: a fixed list of accepted types and a fixed total
`required` over the whole level (spec 15.7). Delivering on wave 1 or wave 5
is the same. With this change, *when* you serve an Observer matters, and the
one left waiting asks for a little more, then lets it go again as you return
to it, and rewards you for coming back.

No fish appears anywhere. The narrative's solitude rule (narrative spec A.2:
no other being enters the sanctuary) stands; the wrasse is design
inspiration only.

## 2. The rule

Only Observers whose level file opts them in (section 5) follow it. Call the
extra amount an Observer currently asks for its **waiting marks** `w`
(0 to `WAITING_CAP` = 3).

At the end of every wave **except the last** (section 4.2), for each
opted-in Observer:

1. **Fed**: it received at least 1 density unit this wave
   (`TurnResult.zone_delivered[i] >= 1`; only accepted particles count, a
   rejected particle is a loss, not a feed). Then `w = max(0, w - 1)`.
2. **Not fed, but could have been**: some particle of a type it accepts was
   emitted this wave (section 4.3), and it has not yet received its need
   (`delivered < required + w`). Then `w = min(3, w + 1)`.
   An Observer that already has its need gains no mark: it is content, and
   it never slips back from met to unmet.
3. **Not fed, and could not have been**: `w` stays.

Its **need** is `required + w`. The win check (spec 15.7) asks for
`delivered >= need` for every Observer.

**Care refund** (score): each mark an Observer gains takes `CARE_POINTS` (50)
off that wave's turn score, and each mark it loses gives 50 back. It is
applied like a combo bonus (after the turn multiplier, not multiplied) and
shown as its own line in the turn's score breakdown ("Waiting: -50",
"Care: +50"). Over a level the sum is never above 0, so serving on time is
always the best score and waiting can never be farmed for points; coming
back recovers what the wait cost. The level's total score is floored at 0.

Worked example, 5 waves, Observer O2 with `required` 4:

| wave | O2 fed? | marks at start | marks after | need after | score line |
|---|---|---|---|---|---|
| 1 | no | 0 | 1 | 5 | Waiting: -50 |
| 2 | no | 1 | 2 | 6 | Waiting: -50 |
| 3 | yes (3) | 2 | 1 | 5 | Care: +50 |
| 4 | yes (2) | 1 | 0 | 4 | Care: +50 |
| 5 (last) | yes (1) | 0 | — (no update) | 4 | — |

Net over the level: 0. Had O2 still held one mark at the end, the net
would be -50.

## 3. Goals, non-goals, anti-goals

Goals
- The player sees which Observer has waited and wants to go to it first.
- Coming back is always possible and always repaid: marks shrink and the
  points they cost come back; waiting never pays more than serving on time.
- The rule is pure simulation, deterministic, and every existing tool
  (verifier, hint follower, rewind, resume, tutorial demos) inherits it.

Non-goals
- No change to levels that do not opt in. The 25 shipped levels behave
  exactly as today until a level file adds the key.
- No new particles, operators, board pieces or losing outcomes. A level lost
  because of marks ends as Incomplete, as today.
- No telemetry change (section 8).

Anti-goals (a failure even if it works)
- Anything that reads as blame or neglect: words such as starving, hungry,
  neglected, ignored, should, failed; red; alarms; shakes; vibration.
- A mark the player could not have avoided (section 4.3).
- Raising the bar at the moment of judgement (section 4.2).
- An Observer ring that visibly empties when a mark is added (section 6.2).

## 4. Rulings on the edges

### 4.1 Cap
The cap is on the **current** marks: `w` is clamped to 0..3 at every update,
so it can rise and fall several times in a level. There is no lifetime
counter.

### 4.2 The last wave
The end-of-wave update does not run after the last wave. The win check uses
the marks as they stood when the last wave began. Reason: the final wave
must never raise the bar at the instant it is judged, and a last-wave feed
needs no mark change after it is over. The care refund therefore never
changes on the last wave. The same holds for a wave that ends the level
early by overload or stasis: it is the wave that is judged, so it changes no
mark either (final review, 2026-11-22).

### 4.3 Marks only when a feed was possible
A wave adds a mark only if at least one particle of a type the Observer
accepts was emitted that wave (from the wave's spawns, before any operator
acts; "accepts any" means any particle). If none was, nothing changes. A
Prism can change a particle's type, but the rule does not count on it: when
no accepted type is emitted, the wave is exempt even if a Prism in stock
could have made one. This keeps marks fair and makes them easy to explain
("its type came this wave and did not reach it").

## 5. Level file

Per collection zone, optional:

```json
{"position": [6, 1], "accepts": ["red"], "required": 4, "waiting": true}
```

- `waiting`: bool, default false. Not a bool is an error. The cap and the
  refund are game constants, not level keys.
- Preconditions, checked in `LevelData._parse()` after `_parse_turns()`
  (collectors are parsed before turns): a level with any waiting Observer
  must have at least 2 Observers and at least 3 turns. Both are **errors**.
  Tutorial demos follow the same rule (they allow up to 3 turns, so a
  3-turn, 2-Observer demo is valid).
- `CollectorDef` gains `waiting: bool`. `required` keeps meaning the base
  amount from the file.
- The header's LEVEL FILE FORMAT documents the key and the rule.
- `tutorial_data.gd` already passes collection-zone entries through to the
  demo level, so demos inherit the key with no change there.

## 6. Simulation and data flow

### 6.1 GameSession (the only place the rule lives)
- New state `_waiting: PackedInt32Array`, one per collector, zero-filled in
  `create()` next to `_delivered`.
- In `_simulate(commit)`, after the local `delivered` copy, compute a local
  `waiting` copy from `result.zone_delivered` and the wave's spawns (section
  2), skip it on the last wave, add the care refund (-50 per mark gained,
  +50 per mark lost) to the turn score before stars, and use `required + waiting` in `_zones_met()`. Commit
  `_waiting = waiting` with `_delivered` only when `commit` is true; a
  preview must not change the session.
- `zone_progress()` keeps `required` (base) and adds `waiting` and `need`;
  `met` becomes `delivered >= need`. `all_zones_met()` uses the committed
  marks.
- The turn digest (`_record_turn`) gains `waiting_after` (per zone) and
  `care_points`; `get_summary()` / `get_attempt_record()` zones carry
  `waiting` and `need`.
- `TurnResult` gains `waiting_after` and `care_points` so the board can
  replay and announce them.
- `hint_planner.gd` `fork_session()` copies `_waiting` (its contract: every
  field a pulse reads is copied; `test_hint_planner` checks fork
  equivalence).
- Rewind, resume, language change and layout flips need nothing: they
  rebuild a fresh session from `_history`, and the marks follow.

### 6.2 What the player sees
- **Every reader switches from `required` to `need`** where it means "how
  much is still asked": `game_board._refresh_zones` (stop recomputing `met`
  from `required`), `_incomplete_reason`, the cell inspector,
  `level_complete.gd` (fail reasons and the density row), the debug status
  and inspector (print base, marks and need), the level verifier and level
  slack.
- **Observer ring on the board**: fills against `need`, but a rise in need
  never makes the fill drop in one frame; it eases down under the
  `StageLight` rules (`LIGHT_EASE_MIN`). A met Observer gains no marks
  (section 2), so a halo never goes out because of waiting. `GridCell` gets a setter for need
  and marks (it only gets `required` once today).
- **Waiting marks**: up to three small, calm marks (◔-style arcs) beside the
  count on the cell when the cell is large enough, and always in the HUD
  Observer row, in existing tokens (`stage.muted` / `light.solus`, no new
  colour, no red), shape not colour alone, mirrored for right to left.
  Marks are part of the Observer row, not a new strip part.
- **Row width**: the HUD reserves width for `required + 3` and three marks
  from the level's start on opted-in rows, so the info strip never widens
  mid-level (portrait strip rule; check `STRIP_FALLBACKS`, `hud.gd`
  PORTRAIT and spec 15.25 together).
- **When marks change on screen**: after the wave's replay, in
  `_finish_replay()`, never mid-cascade.
- **Spoken**: the Observer row's accessible text adds a neutral sentence,
  e.g. "O2 has waited 2 waves; it now asks for 6." At the end of a wave in
  which marks change, one neutral line joins the wave summary. Whole-sentence
  catalog keys, plurals through `I18n.tn`, `Names.observer_tag()` for the
  tag.
- **Care refund**: a line in the turn's score breakdown ("Waiting: -50" /
  "Care: +50"), the same calm style as combo bonuses, never red.
- No haptics event, no sound cue beyond what a collect already plays.

### 6.3 Words
Allowed: wait, waited, waiting, asks for, came back, care. Never: hungry,
starving, neglected, ignored, abandoned, should, failed, punished, debt.
English is the key; all six catalogs get every new key in the same change
(`i18n_extract -- --todo CODE`, then `i18n_pseudo` plain, `--rtl`,
`--size 960x540`, `--size 390x664`). "Waiting" is a common word, not a
proper name: it does not go into `Names`.

## 7. Hints, "What went wrong", tutorial

- **Hints** need no rule change: the planner plays real sessions, so it
  inherits the rule once `fork_session` copies the marks. `hint_player.gd`
  (plain, `--scramble`, `--late`) must still win every level; if the search
  budget (`MAX_LINE_SIMULATIONS` 160) proves too small on a waiting level,
  that is a level-design problem first.
- **What went wrong**: when a level is lost and an opted-in Observer's
  shortfall is no larger than its marks, the existing Observer-shortfall
  item explains it with the marks ("O2 waited on waves 1 and 2 and asked for
  2 more. Try reaching it in an earlier wave."). It names the player's own
  waves only, never the stored solution's feeding schedule (spec 15.11
  no-spoiler rule). No new mistake kind or pictogram in this change.
- **Missed pattern**: no change; if a waiting level reaches `{}` the
  builder adds a fallback.
- **Tutorial**: the first level that uses waiting Observers gets one step:
  a 3-turn demo with 2 Observers, one served late, so its mark appears and
  then shrinks. `test_tutorial` must see the mark in the demo before a
  caption may name it. If captions emphasise the marks, a new calm caption
  kind is added (never `[bad:]`, which is the danger colour).

## 8. Telemetry and saves
- Not sent in this change: `PlayReport.turns()` whitelists its per-turn
  keys and already leaves out `zone_delivered`, so the marks stay local.
  This avoids a consent-text change (spec 15.21 / 15.28).
- `ActionLog` gets nothing (marks are a rule's result, not a player action).
- `SaveManager` gets nothing.

## 9. Levels

The rule needs levels built for it. Measured on the current stored
solutions, the levels with 2 or more Observers and 3 or more waves are 2, 3,
4, 5, 11, 16, 19, 20 and 21. In six of them (2, 3, 4, 5, 11, 20) some
Observer's type is not emitted in at least one wave, which section 4.3
exempts.

**Owner's ruling: retrofit Worlds 4-5.** Waiting Observers go on shipped
levels chosen from 16, 19, 20 and 21 (Undertow and Stillness, where care
fits the story). At least two of them opt in; the builder picks which
Observers, measuring with `level_slack.gd`, so that the rule shows itself in
the intended play. The lowest-numbered opted-in level teaches it with one
tutorial step (section 7). No level is added or renumbered, so the 5x5
layout and the World 5 auto-pulse schedule stay as they are. The stored
solutions are re-planned where needed. Every level that
opts in must pass, in a full run: `verify_levels.gd` (stored solution wins
with 3 stars, doing nothing does not win, escalation lines unchanged in
meaning), `hint_player.gd` (all three modes), and `level_slack.gd` for its
world. Star thresholds are lowered by at most the refund a
stored solution can lose, so that the intended play keeps its 3 stars.

The verifier adds an informational **note** (not a warning; it never fails
a level and never changes an exit code) when an opted-in Observer never
holds a waiting mark in the stored solution's run (the rule never shows
itself in the stored line).

**Owner's ruling, 2026-11-22 (after measuring).** Levels **19** (its
Amplitude Observer) and **20** (its Frequency Observer) opt in. Level 16 is
left out: its full Barrier row gives marks the player cannot avoid (each
side's Emitter is silent in one wave while the type still comes on the
other side). Level 21 is not used. No wave schedule, Emitter or star
threshold changes; the stored solutions may keep feeding every Observer,
so the rule is pressure on a player who leaves the waiting one out, and a
mark is always avoidable by the player. Measured: on 19, leaving the
Amplitude Observer out in wave 1 (the Echo placed for wave 2) costs
"Waiting: -50" and wave 2 gives "Care: +50" back (1240, 3 stars); on 20,
leaving the Frequency Observer out in wave 1 (the Kin placed for wave 2)
costs -50 and wave 2 gives it back (3200, 2 stars). The Decay Observer of
20 was not chosen: its type is not emitted in wave 2 (exempt) and wave 3
is the last, so a wave-1 mark there could never be won back. Level 19
teaches the rule with its tutorial step.

## 10. Tests
- Unit: `test_level_data` / `test_level_progression_format` (the key, its
  type, both preconditions, exact error strings); `test_session` (fed -1,
  unfed +1, exempt wave, cap, floor, no update after the last wave, the win
  check with need, the refund and its net never above 0, preview does not change state);
  `test_hint_planner` (fork equivalence with marks); `test_attempt_analysis`
  (the waiting sentence, no solution schedule); `test_hud_strip` (the
  Observer row's strip size never grows mid-level with marks rising and
  falling); `test_tutorial`; `test_i18n`; `test_display_names`.
- Smoke: a starved state (pulse with nothing placed) on an opted-in level in
  `test_hud_layout_smoke` (1280x720, 960x540, portrait, font 2.0),
  `test_rewind_smoke` (marks match the rewound wave), `screens/shots.gd`
  (a `board_waiting` shot at every scale, both contrast modes, `--lang he`,
  `--touch`, portrait sizes), `i18n_pseudo.gd`.
- One Godot test process at a time on this machine; the full set runs on
  master after the merge, together with the puzzle-b0 session.

## 11. Approaches considered

| | Idea | Trade-off | Outcome |
|---|---|---|---|
| A | Waiting makes a delivery worth more | gentle, but rewards making an Observer wait (a builder check found 300 points for a 3-wave wait) | replaced by the **care refund** |
| B | Waiting pulls the chaos gauge | ties care to Equilibrium; indirect | not chosen |
| C | Waiting raises the need | strongest; closest to blame | **chosen**, softened |
| C1 | extra need stays for the level | a debt | not chosen |
| C2 | first feed pays it all back | forgiving, little pressure | not chosen |
| C3 | each fed wave takes one step back | pressure with a way back | **chosen** |

The owner chose **C3 + a score line**: the need grows while an Observer
waits and shrinks one step per wave it is fed. The first score idea (a bonus
per mark when fed) paid more for waiting than for serving on time, so the
owner chose the **refund**: -50 per mark gained, +50 per mark lost, never
above 0 over a level. Other options were paying only the longest-waiting
Observer, or no score line at all. The softening (cap 3, exempt waves, no last-wave update, eased ring,
word list) is the designer's, to keep C within the story's safety rules.

## 12. Owner's rulings
1. The need grows and shrinks one step per wave (C3).
2. Score: the care refund (section 2), not a bonus.
3. Levels: retrofit Worlds 4-5 (section 9).

## 13. Left to the builder
- Exact mark drawing (arc shape, size threshold for drawing on the cell),
  within the tokens and rules above.
- The exact English of each sentence, within section 6.3's word list.
- Where the care line sits in the score breakdown.
- Which of levels 16, 19, 20, 21 opt in (at least two) and which Observers.
- Whether the verifier's "never shows itself" check is a warning or info:
  ruled a note (section 9).
