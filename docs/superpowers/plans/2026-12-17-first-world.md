# The First World Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give Equilibrium a solvable first stretch. Nine new one-wave boards
come after level 1, built on the matched verbs. Across the whole game, the plan
adds the tap cycle, the live fill and the exact rule. The Observer is the pulse
control, and the first stretch's stars count the fewest pieces.

**Architecture:**
- **Rules** (exact, over, pieces, would-win) live in the pure `GameSession`, and
  every view asks it.
- **The board** changes its input (tap cycle), its ready state (forecast win)
  and its end-of-try flow (a miss keeps the pieces).
- **The HUD** shows Pulse, the wave readout and the score by level data.
- **The levels** are renumbered (+9 from level 2) behind a one-time save
  migration.

**Tech Stack:** Godot 4.6 GDScript (`const preload`, no `class_name`, static
typing, `##` headers), the headless test runner, the level verifier and hint
follower, and the Node API server in `services/equilibrium-api`.

**Spec:** `docs/superpowers/specs/2026-12-17-first-world-design.md`, the design
doc. Read it first; its Parts A-L are cited below as "Part X". The project's
`CLAUDE.md` holds the standing rules and the test commands.

## Global Constraints

- **Engine:** `GODOT=/Applications/Godot.app/Contents/MacOS/Godot`. Run every
  test with `--headless --path .` and add `2>/dev/null`.
- **Rules live in the simulation.** The board, the HUD and the views never add
  up deliveries or decide win, exact, over or ready themselves.
- **Light:** no light rises from 0 to full in under `UiStyle.LIGHT_EASE_MIN`
  (0.5 s) or falls in under 0.8 s, except pointer marks. Halos and breath are
  off under reduced motion and in high contrast.
- **No red** except `board.refused` (the refused edge). A too-many look never
  uses `status.danger`, `stage.chaos`, `board.refused` or `status.good`.
- **Accessibility:** 44 px targets and 12 px text in every form. Spoken texts
  keep their keys (spec 15.23).
- **Languages:** every new or changed player text goes through `I18n.t` /
  `I18n.tn` / `I18n.t_data`, in all six catalogs in the same task:
  `i18n_extract.gd -- --todo CODE` for nl, he, ru, pl, uk and rm, then merge.
  Names come from `Names`, and no working names appear in player text.
- **Cues:** at most 40 characters, starting "New: ", with no key tokens.
- **Words for a miss:** from the never-blame list. "short", "too many", "one
  more than it asks", "send one less" and "take one back" are allowed. "wrong",
  "fail", "error" and "mistake" never appear on the first stretch.
- **Tests:** tests never write the player's save or settings. They point
  `SaveManager` and `SettingsManager` at scratch files, as the smoke tests do.
- **Action log:** a new word goes into `src/systems/action_log.gd`,
  `services/equilibrium-api/src/schemas.js` and `src/measures.js` together.
- **Commits:** the owner commits only when asked. Where a task says "Commit",
  stage the files and leave the commit to the owner's go-ahead. Never push or
  deploy.
- **The game stays whole after every task:** the unit tests (`run_tests.gd`),
  `verify_levels.gd` and `hint_player.gd` pass at the end of each task.

## Review Focus

1. **A tap on the Observer with no piece on a first-stretch board.** It must
   not fire, must say "Place a Kin first.", and must not count a try or end the
   first-visit demo (Task 5.4 test `test_empty_board_observer_tap_does_not_fire`).
2. **Exploring with the tap cycle and then pulsing.** Pieces placed and cleared
   before the tap never cost a star. Stars count only the pieces on the board
   at the tap (Task 5.1 test `test_cleared_pieces_do_not_count`).
3. **A waiting Observer that is fed to exact and then loses a mark.** The need
   drops after the delivery. The exact verdict must use the need at the end of
   the wave (`required + waiting_after`), and the stored lines of levels 48-50
   still win (Task 1.1 test `test_waiting_exact_uses_need_after_the_wave`).
4. **A flip, a language change or Settings right after a first-stretch miss.**
   The board reopens with the pieces kept and the miss shown, never on the
   result screen (Task 5.4 test `_test_miss_survives_reload` in
   `test_board_smoke`).
5. **Running out of stock, then tapping an empty cell, on a touch phone.** The
   red refused edge and "No Kin left. Take one back first." appear, and no red
   placement ghost (Task 3.1 test `test_out_of_stock_tap_is_refused_calmly` in
   `test_board_smoke`).

---

## Phase 1: The exact rule (design Part F)

### Task 1.1: The session judges exactly, and over ends the try

**Files:**
- Modify: `src/systems/game_session.gd` (`zone_progress()` ~459, `_zones_met()` ~713, `_simulate()` ~756-806, header)
- Modify: `src/systems/game_types.gd` (zone state constants)
- Test: `tests/unit/test_session.gd`

**Interfaces:**
- Produces:
  - `GameTypes.ZONE_SHORT: StringName = &"short"`, `ZONE_EXACT = &"exact"`,
    `ZONE_OVER = &"over"`.
  - `static func GameTypes.zone_state(delivered: int, need: int) -> StringName`.
  - Each `zone_progress()` entry gains `"state": StringName`. `"met"` becomes
    `state == ZONE_EXACT`.
  - `GameSession.all_zones_met()` means "all exact".
  - A wave after which any Observer is over (`delivered_after > required +
    waiting_after`) ends the level with `OUTCOME_INCOMPLETE`, also before the
    last wave. In god mode nothing is judged, as today.
  - `GameSession.next_waiting()`: a fed waiting Observer's marks become
    `maxi(marks - 1, delivered_after[i] - required)`, clamped to
    0..`WAITING_CAP`. Its need never falls below what it holds.
    (Superseded by the final review's ruling R1, 2026-12-18: the fed branch
    is `maxi(marks - 1, mini(marks, delivered - required))`, so a fed
    Observer never gains a mark and an overfed one stays over.)

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_session.gd`:
  - `test_exact_wins`: one red particle and `required` 1 gives outcome `win`.
  - `test_too_many_is_incomplete`: wave `[2]` and `required` 1 gives
    `incomplete`, with `zone_progress()[0]` `state == &"over"` and `met == false`.
  - `test_over_before_last_wave_ends_the_try`: waves `[2, 1]`, `required` 1.
    After the first `resolve_pulse()`, `is_finished` is true and `turn_index`
    is 1.
  - `test_short_then_exact_wins`: waves `[1, 1]`, `required` 2, gives `win`.
  - `test_waiting_exact_uses_need_after_the_wave`: build from the waiting
    fixture already in the file. A fed wave that removes a mark, ending at
    exactly `required + marks_after`, wins.
  - `test_fed_mark_never_drops_need_below_held`: required 3 and one mark;
    deliver 4 in wave 1 of 3. The mark stays (need 4), and the try goes on.
  - Update `test_zone_progress` (~580) to expect the `"state"` key.
- [ ] **Step 2: Run them to see them fail.**
  `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_session 2>/dev/null`
  Expected: the new tests FAIL.
- [ ] **Step 3: Implement.**
  - `GameTypes.zone_state()` (short `<`, exact `==`, over `>`).
  - `_zones_met()` uses `==`.
  - `zone_progress()` adds `"state"`.
  - In `_simulate()`, after `waiting` is known: if not god mode,
    `entropy_outcome` is none, and some zone is over against
    `required + waiting[i]`, set `turn_outcome = OUTCOME_INCOMPLETE` before the
    last-wave check.
  - Rewrite the header's PROGRESS lines.
- [ ] **Step 4: Fix the fixtures that won with surplus**:
  - `tests/test_base.gd` `level_dict()` keeps `required` 1 with one particle.
  - Search for `required` in `tests/unit/*.gd` where a test expects a win and
    delivers more. Each such test sets `required` to what it delivers, never
    to an assertion that hides the change.
- [ ] **Step 5: Run the unit suite.**
  `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null`
  Expected: 0 failures except tests owned by Tasks 1.2-1.4. Note those
  failures and fix them in their tasks before Phase 1 ends.
- [ ] **Step 6: Stage** `src/systems/game_session.gd src/systems/game_types.gd tests/`.

### Task 1.2: Readers of "met" show three states, and over is calm

**Files:**
- Modify:
  - `src/main/game_board.gd`: delete its own `met` recomputation at ~4536 in
    favour of `zone_progress()`; give `_incomplete_reason()` (~6970) a too-many
    sentence.
  - `src/ui/observers_readout.gd` (`_is_met` ~205): good only when exact.
  - `src/grid/grid_cell.gd` (~684 "Done", ~1165/~1188 the good colour, ~361/390/749 the full halo): exact only.
  - `src/menus/level_complete.gd` (~946).
  - `src/debug/debug_commands.gd` (~1410).
  - `tests/level_verifier.gd` (`why_not_won` ~689, `need_text` ~720).
- Test:
  - `tests/unit/test_board_visuals.gd`: `test_cell_roles` stops pinning
    "Done: 9 of 7"; it now pins "9 of 7: two more than it asks".
  - `tests/unit/test_observers_readout.gd`, `tests/unit/test_hud_parts.gd`:
    the fixtures build `state`.
  - `tests/unit/test_stage_light.gd`: `observer_fill(9, 4)` stays clamped at
    1.0.

**Interfaces:**
- Consumes: `zone_progress()[i].state` (Task 1.1).
- Produces:
  - The Observer cell's accessible text for over: `"%d of %d: %d more than it asks"`.
  - The short spoken form: `"%d of %d: one more than it asks"` and its plural,
    through `I18n.tn`.
  - `_incomplete_reason`: `"%s got %d of %d: one more than it asks."` and its
    plural.

- [ ] **Step 1: Update the named tests** to expect exact-only good looks and
  the over texts. Run them to see them fail.
- [ ] **Step 2: Implement.** An over Observer draws `light.solus`/`stage.muted`
  with no "Done" and no good colour, so it reads calm, not done.
- [ ] **Step 3: Add the new keys to all six catalogs** (`--todo`, translate, merge).
  Run: `$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null`
  Expected: unresolved 0, missing 0, broken 0.
- [ ] **Step 4: Run** `run_tests.gd -- test_board_visuals test_observers_readout test_hud_parts test_stage_light test_i18n`. Expected: PASS.
- [ ] **Step 5: Stage.**

### Task 1.3: What happened, hints and patterns know too many

**Files:**
- Modify:
  - `src/systems/attempt_analysis.gd` (`KINDS` ~81-104, `_find_win_blockers` ~377-411).
  - `src/systems/missed_pattern.gd` (~56-96).
  - `src/systems/hint_planner.gd` (`current_holds` ~190, correction gain ~232, `_broad_text` ~851).
  - `src/systems/follow_plan.gd` (`on_line` ~224, only if it reads `>=`).
- Test: `tests/unit/test_attempt_analysis.gd`, `tests/unit/test_missed_pattern.gd`, `tests/unit/test_hint_planner.gd`

**Interfaces:**
- Produces:
  - `AttemptAnalysis.KIND_TOO_MANY := &"too_many"`. Its note text is
    `"%s got %d of %d: one more than it asks."` and its advice
    `"Try: send one less."` (plural forms through `I18n.tn`).
  - `HintPlanner.current_holds()` is true only when the current line wins
    under the exact rule.

- [ ] **Step 1: Write the failing tests.**
  - `test_too_many_note`: a try that delivers 5 of 4 yields a note of kind
    `too_many` naming the Observer tag and "5 of 4".
  - `test_no_advice_to_send_more_when_over`: the "Denser particles" pattern is
    not offered when it would push a zone over.
  - `test_hint_ready_means_exact_win`.
- [ ] **Step 2: Run them to see them fail.**
- [ ] **Step 3: Implement.** Reconcile the old "spilled over a collector's cap"
  wording in comments to the new kind.
- [ ] **Step 4: Catalogs** (six languages). Run `i18n_extract.gd` and expect 0/0/0.
- [ ] **Step 5: Run** `run_tests.gd -- test_attempt_analysis test_missed_pattern test_hint_planner test_follow_plan`. Expected: PASS.
- [ ] **Step 6: Stage.**

### Task 1.4: Celebration only for a win

**Files:**
- Modify: `src/main/game_board.gd` (the wave line's "PERFECT WAVE" ~6797, ~6845), `src/autoload/audio_manager.gd` (perfect chord ~717)
- Test: `tests/ui/test_board_smoke.gd` (new `_test_no_celebration_on_a_miss`)

**Interfaces:** none new. A turn whose `outcome` ends the try without a win
shows no "PERFECT WAVE" and plays no perfect chord. The score formula is
unchanged.

- [ ] **Step 1: Write the smoke pass.** Load a level edited in the test
  (`level_dict` with wave `[2]`, `required` 1), pulse, and finish the replay.
  Assert the status line has no "PERFECT WAVE" and that
  `AudioManager.last_played` (or the recorder the audio tests already use) has
  no perfect chord.
- [ ] **Step 2: Run it to see it fail; implement the gate**
  (`result.outcome == OUTCOME_NONE or OUTCOME_WIN`); run it to see it pass.
  `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null`
- [ ] **Step 3: Stage.**

### Task 1.5: The quick fix for levels 29-55, demos and texts

**Files:**
- Modify: `src/levels/data/world_2..5/level_29.json` to `level_55.json`. Only
  the Observers whose stored solution over-delivers change.
- Modify: tutorial demos that over-deliver: level 32 steps 2-3, and any the
  verifier now flags.
- Modify: texts that name a changed need (level 38's `"hint"` "needs 60 of 70"),
  in all six catalogs.
- Modify: `tests/level_verifier.gd`, so a tutorial demo that ends with any
  Observer over its number fails.
- Create: `tests/_scratch_exact_fix.gd`, a throwaway that plays each stored
  solution and prints `level, zone, delivered, required`. Delete it and its
  `.uid` before staging.

- [ ] **Step 1: Run the scratch probe.** Expected: the 22 levels and 28
  Observers measured on 2026-12-16 (e.g. L32 63/36, L41 86/83, L36 16/11 and 14/7, L54 55/34).
- [ ] **Step 2: Set each listed `"required"`** to its delivered value. Add one
  `_design` line: "2026-12-17 exact rule: required set to the stored line's
  delivery (was N); redesign in project 2."
- [ ] **Step 3: Fix the demos** the verifier flags, by setting their
  `"required"` to what they deliver.
- [ ] **Step 4: Update the texts naming changed numbers**, then the catalogs.
- [ ] **Step 5: Run the full checks.**
  - `$GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null`:
    all 55 pass, with no new FLAT warning that was not there before. Compare
    with a run on `git stash`.
  - `$GODOT --headless --path . --script res://tests/hint_player.gd 2>/dev/null`:
    exit 0.
  - `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null`:
    0 failures.
- [ ] **Step 6: Delete the scratch file and stage.**

---

## Phase 2: Live fill and the ready Observer (design Parts D, E)

### Task 2.1: The forecast in the simulation

**Files:**
- Modify: `src/systems/game_session.gd`
- Test: `tests/unit/test_session.gd`

**Interfaces:**
- Produces:
  - `func GameSession.fill_after(preview: TurnResult) -> Array[Dictionary]`.
    Each entry is `{zone_index: int, delivered_now: int, delivered_after: int,
    need_after: int, state: StringName}`, where `need_after = required +
    preview.waiting_after[i]` (falling back to `zone_need(i)` when
    `waiting_after` is empty). It returns `[]` for a null preview.
  - `func GameSession.would_win(preview: TurnResult) -> bool`, which is
    `preview != null and preview.outcome == OUTCOME_WIN`.

- [ ] **Step 1: Write the failing tests.**
  - `test_fill_after_short_exact_over`: three single-wave fixtures give
    `state` values short, exact and over, with the right numbers.
  - `test_fill_after_changes_nothing`: zone_progress is the same before and
    after the call.
  - `test_would_win_matches_resolve`: `would_win(preview_pulse())` equals the
    outcome of the following `resolve_pulse()` on five fixtures.
- [ ] **Step 2: Run, see them fail. Implement. Run, see them pass.**
- [ ] **Step 3: Stage.**

### Task 2.2: One meaning of ready on the board

**Files:**
- Modify: `src/main/game_board.gd`:
  - `follow_ready()` ~2099 stays for the follow-me pins;
  - `_guided_ready_to_pulse()` ~4379 is removed;
  - `_plan_status()` ~4284;
  - `_update_preview()` ~5516;
  - `observer_ready_level()` ~6202.
- Test: `tests/ui/test_board_smoke.gd`, `tests/unit/test_follow_plan.gd`

**Interfaces:**
- Consumes: `GameSession.fill_after()`, `would_win()`.
- Produces:
  - `func GameBoard.board_ready() -> bool`: the cached
    `would_win(_preview)` while planning, else false.
  - `func GameBoard.forecast() -> Array[Dictionary]`: the cached
    `fill_after(_preview)` for views and tests.
  - `_plan_status()` returns the ready line when `board_ready()`.
  - The follow-me "board equals stored wave" still drives the guide line, but
    no longer the ready line.
  - **Follow-me's wave moment:** on a wave before the last, with follow-me on
    and `follow_ready()` true, the status is the follow wave line:
    - `"Now tap the %s to send this wave."` where Pulse is hidden;
    - today's `_ready_line()` where Pulse shows.
    The Pulse and Observer halos light as today. There is no triangle and no
    breath (those are `board_ready()` only).
  - `board_ready()` applies on every level, and `Hud.set_pulse_ready()` lights
    on it too.

- [ ] **Step 1: Write the failing smoke checks.**
  - On level 1, place the Kin on the solution cell, and then `board_ready()` is
    true and the status is the ready line.
  - On a test level with two winning layouts, the second (non-stored) layout
    is ready too.
  - With a layout that is exact on one Observer and short on another,
    `board_ready()` is false.
- [ ] **Step 2: Implement:** compute `fill_after` and `would_win` once in
  `_update_preview()`; remove `_guided_ready_to_pulse()`; rewire its callers.
- [ ] **Step 3: Run** `test_board_smoke.gd` (and `-- --follow`) and
  `run_tests.gd -- test_follow_plan test_tutorial_policy`. Expected: PASS.
- [ ] **Step 4: Stage.**

### Task 2.3: The Observer's ghost, spill, triangle and breath

**Files:**
- Modify:
  - `src/grid/grid_cell.gd` (`_draw_collector` ~1164, `observer_layout` ~1245,
    `drawn_labels` ~604, `set_delivered`/`set_need` ~369-393): add a forecast
    state;
  - `src/ui/look/look_level.gd`: three new rows;
  - `src/ui/stage_light.gd`: the ghost easing;
  - `src/ui/hud_icons.gd`: reuse the `&"play"` strokes.
- Modify: `src/main/game_board.gd`, which feeds `forecast()` and `board_ready()`
  to the cells after each preview.
- Create: `screens/observer_states_mock.gd`, a scratch shot script for the
  owner's mock. It is not exported, like `screens/`.
- Test: `tests/unit/test_cell_labels.gd`, `tests/unit/test_board_visuals.gd`, `tests/unit/test_look_level.gd`, `tests/unit/test_stage_light.gd`

**Interfaces:**
- Produces:
  - `func GridCell.set_forecast(delivered_after: int, need_after: int, state: StringName) -> void`.
    Passing `delivered_after == -1` clears the forecast.
  - `func GridCell.set_ready(on: bool) -> void`.
  - `static func LookLevel.observer_breath(level: int) -> bool` (FULL and LIGHT
    only).
  - `static func LookLevel.observer_ghost(level: int) -> StringName`:
    `&"glass"`, or `&"outline"` in high contrast.
  - `static func LookLevel.observer_spill(level: int) -> StringName`:
    `&"glow"`, `&"plain"` (reduced motion) or `&"outline"` (high contrast).
  - `GridCell.forecast_shown` defaults to false, so the tutorial stage and the
    title stage stay unchanged. The board sets it to true.
- Rules (design Part D):
  - The count shows the forecast in the ghost style while it differs from now.
  - The ghost arc eases through a `StageLight` (0.5 s up, 0.8 s down) and jumps
    under reduced motion.
  - The spill sits outside the rim in `light.solus`, never a good or red token.
  - `observer_layout()` reserves the wider of now and forecast, so the form
    does not jump.
  - The triangle draws in the ring's centre on FORM_RING. On FORM_PLATE and
    FORM_STACKED it replaces the type icon.
  - The breath is the cell's own `light.solus` glow over 6 s (StageLight
    breath).

- [ ] **Step 1: Write the failing unit tests.**
  - `test_cell_labels`: every forecast count text from "0/1" to "12/9" fits the
    cell's form at 24-104 px; the form never changes between now and forecast.
  - `test_look_level`: the three new rows over FULL, LIGHT, REDUCED and
    CONTRAST.
  - `test_board_visuals`: an over forecast draws no `status.good` and no red
    token; a ready cell draws the triangle strokes.
- [ ] **Step 2: Implement until they pass.**
- [ ] **Step 3: Owner mock.** Run
  `$GODOT --path . --script res://screens/observer_states_mock.gd -- --out <scratchpad>/observer_mock`
  for short / ready / over on 104 px and 32 px cells in normal and high
  contrast. Send the PNGs to the owner with SendUserFile. Building continues;
  the owner's notes are applied when they come.
- [ ] **Step 4: Run** `run_tests.gd -- test_cell_labels test_board_visuals test_look_level test_stage_light test_hud_icons` and `test_hud_layout_smoke.gd`. Expected: PASS.
- [ ] **Step 5: Stage.**

### Task 2.4: Spoken forecast and the ready name

**Files:**
- Modify: `src/main/game_board.gd` (`_update_cell_a11y` ~4708, `_say_edit`, `place_operator_at` ~2631, `rotate_operator_at` ~2675, `remove_operator_at` ~2698, `observer_pulse_sentence` ~4362)
- Test: `tests/ui/test_board_smoke.gd`, the catalogs

**Interfaces:**
- Produces:
  - After an edit, the announcement ends with one sentence for each Observer
    whose forecast changed: `"%s: %d of %d after the pulse."` (the tag form on
    boards with more than one).
  - Becoming ready adds `"Ready: tap the %s or press %s."` once.
  - A ready Observer's accessible name is `"%s, ready: tap or press %s to pulse."`.

- [ ] **Step 1: Write the failing smoke checks.**
  - Placing the level 1 Kin announces "Observer: 2 of 2 after the pulse." and
    the ready sentence.
  - A rotate that changes nothing about the forecast adds no forecast sentence.
- [ ] **Step 2: Implement. Catalogs.** Run `i18n_extract` (0/0/0) and
  `i18n_pseudo.gd` (exit 0).
- [ ] **Step 3: Stage.**

---

## Phase 3: The tap cycle (design Part C)

### Task 3.1: Board input: tap, Enter, placement facing right, running out

**Files:**
- Modify: `src/main/game_board.gd`:
  - `_activate_cell` ~4792;
  - `place_operator_at` ~2631;
  - `rotate_operator_at` ~2675 (drop `_place_dir = op.dir`);
  - `_rotate_target` ~4824 (drop the armed pre-turn);
  - the disarm at 0 stock ~2646 and ~4441;
  - the placement ghost ~6082;
  - `_plan_status` ~4284;
  - the INPUT header ~505-547.
- Test: `tests/ui/test_board_smoke.gd`, `tests/ui/test_touch_hints_smoke.gd`

**Interfaces:**
- Produces:
  - **A tap or Confirm on a piece:**
    - facing right, down or left: `rotate_operator_at(pos)`, logged `rotate`;
    - facing up: `remove_operator_at(pos, "cycle")`, announced "Cell
      cleared.".
    - The piece becomes `_selected` (the current piece), with no "pick" event.
  - **A tap on an empty cell:**
    - with a type armed and in stock: `place_operator_at(pos)` facing
      `Vector2i.RIGHT`;
    - armed and out of stock: `_reject(pos, "No %s left. Take one back first.")`,
      logged `refuse` `what: place` `why: stock`, or the existing stock why
      code.
  - `func GameBoard.place_facing() -> Vector2i` always returns `Vector2i.RIGHT`;
    `_place_dir` is deleted.
  - R and the Turn button wrap (`rotate_operator_at`) and never clear.
  - The touch status line reads: `"Tap to turn. After up, a tap takes it away.
    Drag to move."`

- [ ] **Step 1: Write the failing smoke passes** in `test_board_smoke`:
  - `_test_tap_cycle`: five taps on one cell give placed right, down, left,
    up, then cleared; the announcements match; stock returns to 1.
  - `_test_enter_cycles`: the same sequence with Confirm.
  - `_test_r_wraps`: R on a piece facing up turns it right and does not clear.
  - `_test_place_always_right`: after turning a piece to down, a new placement
    faces right.
  - `test_out_of_stock_tap_is_refused_calmly`: with stock 0, a tap on an empty
    cell gives `GridCell.refused()` on that cell and the status "No Kin left.
    Take one back first.", with no ghost drawn.
  - Update `test_board_smoke.gd:4923-4928`, which pins the remembered
    direction.
- [ ] **Step 2: Implement until they pass.**
- [ ] **Step 3: Update** `test_touch_hints_smoke` for the new status line.
- [ ] **Step 4: Catalogs.** Run `i18n_extract` and expect 0/0/0.
- [ ] **Step 5: Run** `test_board_smoke.gd`, `test_touch_hints_smoke.gd`, `test_rewind_smoke.gd`, `test_hint_smoke.gd`. Expected: PASS.
- [ ] **Step 6: Stage.**

### Task 3.2: The action-log word `cycle`, on the server first

**Files:**
- Modify: `services/equilibrium-api/src/schemas.js` (remove `how` words),
  `services/equilibrium-api/src/measures.js` (doc of `place_remove`), the
  server's tests.
- Modify: `src/systems/action_log.gd` (`REMOVE_HOWS` ~138, header ~41)
- Test: `tests/unit/test_action_log.gd`, `cd services/equilibrium-api && npm test`

**Interfaces:**
- Produces: `ActionLog.REMOVE_HOWS = ["button", "key", "secondary", "hold", "cycle"]`.

- [ ] **Step 1: Add `cycle`** to the server schema and its tests. Run
  `npm test` in `services/equilibrium-api`. Expected: PASS.
- [ ] **Step 2: Add `cycle` to `REMOVE_HOWS`.** Run
  `run_tests.gd -- test_action_log`. Expected: PASS (it compares with
  schemas.js).
- [ ] **Step 3: Stage.** The server deploy is the owner's step and must
  happen before the game build ships. Note this in the release notes of Task 7.2.

### Task 3.3: Follow me under the cycle

**Files:**
- Modify: `src/systems/follow_plan.gd` (the STEPS/THE ORDER header ~38-61, `steps()`, `_play()` ~670, the tempo block), `src/ui/follow_marks.gd` (a removal is drawn with tap rings ~80-86, ~482), and in `src/main/game_board.gd` `_follow_guide()` ~2372-2431 and the tiny forms ~2338
- Test: `tests/unit/test_follow_plan.gd`, `tests/unit/test_follow_marks.gd`, `tests/ui/test_board_smoke.gd -- --follow`

**Interfaces:**
- Produces:
  - A `turn` step's `taps` counts cycle taps.
  - A turn that crosses up is 2 or more taps: clear, then a fresh place facing
    right, then further turns.
  - A `remove` step's `taps` is the taps to clear. Its pose shows tap rings,
    not the hold ring.
  - Guide lines:
    - `"Follow me: tap the framed %s until it is gone."` (tiny: `"Tap the
      frame."`);
    - `"Follow me: tap the framed %s until it faces %s."` (no R in the written
      form for a crossing turn).
  - `test_no_follow_level_needs_a_removal` and the "a turn is at most three
    taps" rule are rewritten to the cycle's counts.

- [ ] **Step 1: Re-pin the step tables** from the real level files with the
  cycle counts (the test helper `_play_level`). Run them to see them fail.
- [ ] **Step 2: Implement** the cycle in `FollowPlan`'s model and the painter.
- [ ] **Step 3: Measure the tempo again.** Every wave must still fit `FIT_SEC`
  (5.8 s) after `tempo()`. Pin the new durations.
- [ ] **Step 4: Run** `run_tests.gd -- test_follow_plan test_follow_marks test_board_marks` and `test_board_smoke.gd -- --follow`, plus the follow passes of `test_wave_timing_smoke`, `test_rewind_smoke`, `test_rotation_smoke` and `test_language_smoke`. Expected: PASS.
- [ ] **Step 5: Catalogs. Stage.**

### Task 3.4: Tutorial taps and captions

**Files:**
- Modify: `src/ui/tutorial_stage.gd` (one tap ring per demo action ~1097),
  `src/levels/tutorial_data.gd` (a `place` action facing right, and `turn` and
  `clear` actions), the level 1 and level 32 tutorials (captions and
  `caption_touch`)
- Modify: `tests/level_verifier.gd`: levels 1-14 (in the new numbering after
  Phase 6; levels 1-5 until then) may only place facing right.
- Test: `tests/unit/test_tutorial.gd`, `verify_levels.gd`

**Interfaces:**
- Produces:
  - The tutorial stage draws one tap ring per cycle tap (a turn of two steps
    is two rings).
  - Level 1's tutorial shows a placement facing right. Level 32's removal
    caption becomes "Remove the [subtractor:Tide]: | tap it until it goes." and
    its touch caption matches.

- [ ] **Step 1: Write the failing test** `test_demo_taps_follow_the_cycle`:
  for every tutorial of levels 1-5, the tap rings equal the cycle taps.
  Run it to see it fail.
- [ ] **Step 2: Implement. Catalogs.** Run `test_tutorial` and
  `verify_levels.gd`. Expected: PASS.
- [ ] **Step 3: Stage.**

---

## Phase 4: The HUD by level data (design Part H)

### Task 4.1: HudReveal data rows

**Files:**
- Modify: `src/systems/hud_reveal.gd` (ALWAYS, DATA_IDS, `shown()`, header), `src/levels/level_data.gd` (the `"stars_by"` key, see Task 5.1; this task needs only `turns` and `has_auto_pulse()`)
- Test: `tests/unit/test_hud_reveal.gd`

**Interfaces:**
- Produces:
  - `ALWAYS` = Hint, Tutorial, Restart, Menu, Settings.
  - `DATA_IDS` adds `&"PulseButton"` (shown while `level.has_auto_pulse()`) and
    `&"WaveIndicator"` (shown while `level.turns > 1`).
  - `&"ScoreDisplay"` stays BY_LEVEL and is never shown when
    `level.stars_by_pieces`, even with `show_all`.
  - `show_all` never shows a data row.
  - `shown()` and `shown_controls()` gain a last parameter
    `won_before: bool = false`.
    - `&"ParChip"`: on a `stars_by_pieces` level it is shown only when
      `won_before`, and never by `show_all`.
    - Otherwise it is BY_LEVEL (14 after Task 6.1).
    - The board passes `SaveManager.get_stars(n) > 0`.

- [ ] **Step 1: Write the failing tests.**
  - `test_pulse_follows_the_countdown`: a level with
    `"auto_pulse": null` gives no PulseButton, and with 60 s it shows.
  - `test_wave_readout_follows_waves`: turns 1 hides it, turns 2 shows it.
  - `test_show_all_never_brings_back_data_rows`.
  - `test_par_chip_on_piece_levels_after_a_win`.
- [ ] **Step 2: Implement.** Today every shipped level has `auto_pulse` and
  level 1 has one wave, so level 1 now hides the wave readout. That is
  expected; record it in Task 4.2's fallbacks.
- [ ] **Step 3: Run** `run_tests.gd -- test_hud_reveal`. Expected: PASS.
- [ ] **Step 4: Stage.**

### Task 4.2: BoardLayout with no Pulse

**Files:**
- Modify: `src/ui/board_layout.gd` (INPUT doc ~26-62, `_stack_heights` ~696, wings ~961/~1031, header rules ~174-185), `src/ui/hud.gd` (`_measure_parts` ~2052-2119, `_apply_plan`)
- Test: `tests/unit/test_board_layout.gd`, `tests/ui/test_hud_layout_smoke.gd`

**Interfaces:**
- Produces:
  - `BoardLayout.plan()` accepts `parts` without `"pulse"`. The control row is
    then the tray and the round buttons, centred.
  - The right wing keeps its measured parts.
  - No rule "Pulse in the bottom trailing corner" applies when the part is
    absent.

- [ ] **Step 1: Write the failing unit tests** in `test_board_layout`:
  - `test_plan_without_pulse_landscape`;
  - `_upright`;
  - `_wings`: every part placed, no overlap, the row centred, the right wing
    present.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** `test_hud_layout_smoke.gd` with a test level that has no
  countdown. Add one such level to `CLEAN_LEVELS` through a fixture or a
  temporary data edit, as the smoke already does for injected levels.
  Re-record every `LAYOUT_FALLBACKS` line that changes, with its reason.
- [ ] **Step 4: Run** `run_tests.gd -- test_board_layout test_hud_pills test_row_baseline` and `test_hud_layout_smoke.gd`. Expected: PASS.
- [ ] **Step 5: Stage.**

### Task 4.3: Lines with no Pulse

**Files:**
- Modify: `src/main/game_board.gd`:
  - `_plan_status` ~4314-4318;
  - `_ready_line*` ~4328-4360;
  - the replay status spoken text;
  - the spoken "Wave %d of %d" texts ~6800-6824 on one-wave levels.
- Modify: `src/ui/hud.gd` (key line: "P pulse" stays while the level has any
  pulse control).
- Test: `tests/ui/test_board_smoke.gd`, `tests/ui/test_shell_smoke.gd` (~1050), catalogs

**Interfaces:**
- Produces, where Pulse is hidden:
  - plan status `"Place a Kin, then tap the %s."`;
  - with nothing to place, `"Tap the %s to send this wave."`;
  - ready line `"Now tap the %s."`, spoken `"Now tap the %s, or press %s on
    it."`, short `"Tap the %s."`;
  - no "Tap the triangle." (`_ready_tiny` returns "" when Pulse is hidden);
  - one-wave levels drop "Wave 1 of 1" from spoken texts.

- [ ] **Step 1: Write the failing smoke checks** on a level with
  `"auto_pulse": null` (injected) for each line above. Run them to see them fail.
- [ ] **Step 2: Implement.** Run the catalogs, `i18n_pseudo.gd` (also `--rtl`
  and `--size 390x664`), `test_board_smoke` and `test_shell_smoke`.
  Expected: PASS.
- [ ] **Step 3: Stage.**

---

## Phase 5: Stars by fewest pieces, the miss flow (design Parts E, G)

### Task 5.1: Piece stars in the session

**Files:**
- Modify:
  - `src/levels/level_data.gd`: the `"stars_by"` key, `"score"` (default) or
    `"pieces"`. With `"pieces"`, `"stars"` is optional; read it into
    `var stars_by_pieces: bool`. Update the format doc.
  - `src/systems/game_session.gd`: count pieces at each committed pulse;
    compute the stars.
  - `src/systems/score_manager.gd`: add `stars_for_pieces`.
  - `src/systems/par_count.gd`: new contract; `of_solution()` counts the most
    pieces at a pulse.
- Test: `tests/unit/test_session.gd`, `tests/unit/test_par_count.gd`, `tests/unit/test_level_data.gd` (or the file that tests parsing)

**Interfaces:**
- Produces:
  - `LevelData.stars_by_pieces: bool`.
  - `static func ScoreManager.stars_for_pieces(won: bool, used: int, best: int) -> int`:
    0 if not won; 3 if `used <= best`; 2 if `used == best + 1`; else 1.
  - `GameSession.pieces_at_pulse: Array[int]`: operators on the board at each
    committed pulse.
  - `func GameSession.pieces_used() -> int`: their max, or the board count now
    while nothing is committed.
  - `GameSession.par_best: int`, set at `create()` from
    `ParCount.of_solution(level)`. GameSession may preload ParCount; check for
    a preload cycle and, if there is one, compute in LevelData.
  - `result.stars` and `session.stars` use `stars_for_pieces` when
    `level.stars_by_pieces`.
  - `ParCount.of_solution(level)` gives the most pieces on the board at any
    pulse of the stored line. `ParCount.used_so_far(pulse_counts, board_now)`
    keeps its signature with the new meaning.

- [ ] **Step 1: Write the failing tests.**
  - `test_piece_stars`: best 1; a win with 1 piece gives 3, with 2 gives 2,
    with 3 gives 1, and a miss gives 0.
  - `test_cleared_pieces_do_not_count`: place 3, remove 2, pulse; `used` is 1.
  - `test_par_counts_pieces_at_the_pulse`.
  - `test_pieces_level_needs_no_score_thresholds`.
- [ ] **Step 2: Run, see them fail. Implement. Run, see them pass.**
- [ ] **Step 3: Rewrite ParCount's header**, and the par lines in CLAUDE.md
  later (Task 7.1).
- [ ] **Step 4: Run** `run_tests.gd`. Expected: 0 failures.
- [ ] **Step 5: Stage.**

### Task 5.2: The fewest-pieces proof and one-wave static play

**Files:**
- Create: `tests/piece_prover.gd`, pure and static: `prove_minimum(level: LevelData, deadline_ms: int) -> Dictionary`.
- Modify: `tests/level_verifier.gd`. On a `stars_by_pieces` level, run the
  proof. On a one-wave level, skip the static-play check (`turns == 1`).
- Test: `tests/unit/test_piece_prover.gd`

**Interfaces:**
- Produces: `prove_minimum()` returns `{best: int, proven: bool, searched: int,
  ms: int, counterexample: Array}`. It searches every layout of `best - 1` or
  fewer pieces: each piece is any free cell times four facings, one type only,
  and a layout's order does not matter. It searches by increasing count and
  prunes layouts whose pieces are all off every Emitter's reachable lines.
  `proven` is false if a winner is found or the deadline (60 000 ms) passes.
- The verifier fails a pieces level when `proven` is false, printing the
  counterexample or "timed out".

- [ ] **Step 1: Write the failing tests** on hand-built small levels.
  - Best 1 on a 3x3 board: proven.
  - A level whose stored line uses 2 but 1 can win: not proven, with the
    counterexample.
  - A deadline of 1 ms: not proven, timed out.
- [ ] **Step 2: Implement.** Start from `tests/slack_analyzer.gd`
  `search_static` (~321) and its `_free_cells`.
- [ ] **Step 3: Run** `run_tests.gd -- test_piece_prover` and `verify_levels.gd`.
  Expected: PASS, with level 1 unchanged until Task 5.3 marks it.
- [ ] **Step 4: Stage.**

### Task 5.3: The hidden score, and level 1 to piece stars

**Files:**
- Modify:
  - `src/main/game_board.gd`: no points in the wave line or announcements on
    pieces levels (~6787-6847, ~6947);
  - `src/menus/level_complete.gd` (~58, ~1236-1247): stars plus
    `ParCount.result_text()` only;
  - `src/menus/level_select.gd` (~794-820): stars only;
  - `src/levels/save_manager.gd`: `record_pieces(n, used)` and
    `get_fewest_pieces(n)`;
  - `src/debug/debug_commands.gd` (`win`, ~1184);
  - `src/ui/par_chip.gd` and `hud.gd`: the chip shows only after the level's
    first win (`SaveManager.get_stars(n) > 0`).
- Modify: `src/levels/data/world_1/level_01.json`: `"stars_by": "pieces"`, drop
  its score thresholds, `allow_static` stays.
- Test: `tests/ui/test_full_game.gd` (level 1 now expects stars by pieces),
  `tests/ui/test_result_tabs_smoke.gd`, `tests/ui/test_menus_smoke.gd`,
  `tests/unit/test_save_manager.gd`

**Interfaces:**
- Consumes: `LevelData.stars_by_pieces`, `GameSession.pieces_used()`, `par_best`.
- Produces: `SaveManager.record_pieces(n: int, used: int) -> void` (keeps the
  fewest) and `get_fewest_pieces(n: int) -> int` (0 = none).

- [ ] **Step 1: Write the failing checks.**
  - The result screen of a level 1 win has no "Score" label and shows
    "You used 1; best is 1.".
  - The level select card of level 1 has no "Best" line.
  - The level 1 board writes no "+N" during the replay.
- [ ] **Step 2: Implement. Catalogs.** Run the smokes named above and
  `test_full_game.gd`. Expected: PASS.
- [ ] **Step 3: Stage.**

### Task 5.4: A miss on a pieces level keeps the pieces

**Files:**
- Modify: `src/main/game_board.gd`:
  - `_begin_ending` ~6901;
  - `_finish_replay` ~6751;
  - the routes to `level_complete` (~1336, 1756, 4875, 5088, 5236, 7243);
  - `reload_params` ~5014;
  - `get_resume_state` ~2845;
  - `layout_flip_blocked` ~2877;
  - `_activate_cell` (the empty-board Observer refusal);
  - a new RETRY block in the header.
- Test: `tests/ui/test_board_smoke.gd`, `tests/ui/test_full_game.gd` (move `_test_failure_and_mistakes` to a score level), `tests/ui/test_rotation_smoke.gd`, `tests/ui/test_language_smoke.gd`

**Interfaces:**
- Produces:
  - **After a miss** on a `stars_by_pieces` level, the board records the try as
    today: `note_attempt`, `note_fail`, `level_finished` (outcome
    `incomplete`) and the count.
  - **It then does not open the result screen.** The end banner reads as
    today; then the board returns to planning on a NEW `GameSession` holding
    the same pieces (`func GameBoard._begin_retry() -> void`), with the
    Observer's miss text kept on its cell and on the status line:
    - `"%d of %d: one short."` / `"%d of %d: %d short."`;
    - `"%d of %d: one too many."` / `"%d of %d: %d too many."`;
    followed on the status line by `"Change the board, then tap the %s."`.
    The pieces were in stock and are placed again in the new session. The
    `WavePacer` restarts and the timing rows start again.
  - **The action log** gets `restart` and then one `place` per kept piece, with
    no new kind, word or key. If the server schema refuses that shape, STOP
    and report: the alternative changes the Detailed text.
  - **Show me (design Q1, decided a):** after two misses in one visit, the
    follow-me demo plays once, as if `follow_on` were true for this visit.
  - **No pulse from an empty board** on a pieces level: an Observer tap with
    `session.grid.operator_count() == 0` does not fire. It sets the calm status
    `"Place a %s first."` (not red; no refused edge), logs `refuse`
    `what: pulse`, and counts no try. If `refuse` has no `pulse` "what",
    log nothing instead.
  - **The resume state** carries `"miss": {"text": String, "count": int}`. A
    flip, a language change or Settings reopens the board with the pieces and
    the miss text, never the result screen.
  - `func GameBoard.misses_this_visit() -> int` (for tests).
  - **A win** goes to the result screen as today.

- [ ] **Step 1: Write the failing smoke passes.**
  - `_test_miss_keeps_pieces`: level 1 with the Kin facing down (a miss), then
    the replay ends. Expected: no screen change; the Kin is still on its cell;
    `get_attempts(1) == 1`; the status is "0 of 2: two short.".
  - `test_empty_board_observer_tap_does_not_fire`: tap the Observer on a fresh
    level 1. Expected: phase stays plan, attempts 0, status "Place a Kin
    first.".
  - `_test_two_misses_show_me`: after two misses, `follow_active()` is true.
  - `_test_miss_survives_reload`: a miss, then a language change to Dutch and
    back. Expected: the board, the pieces and the miss text are back.
- [ ] **Step 2: Implement until they pass.**
- [ ] **Step 3: Move** `test_full_game`'s failure pass to a score level (the
  first score level with "What happened").
- [ ] **Step 4: Catalogs.** Run `test_board_smoke`, `test_full_game`,
  `test_rotation_smoke`, `test_language_smoke` and `i18n_pseudo`. Expected:
  PASS.
- [ ] **Step 5: Stage.**

---

## Phase 6: The first stretch (design Parts A, B, I, K, L)

### Task 6.1: Renumber 2-55 to 11-64 and migrate saves

**Files:**
- Modify:
  - `src/systems/game_types.gd`: `WORLD_SIZES = [31, 13, 6, 9, 5]`; add
    `FIRST_STRETCH_LAST := 10` and `LEVEL_OFFSET_V5 := 9` (doc only).
  - Every `src/levels/data/world_*/level_NN.json` for NN ≥ 2: rename the files
    from the top down and update `"id"`/`"number"`. The world folders move only
    if `world_of()` changes; with Hum at 31 no file changes world, because old
    2-22 become 11-31.
  - `src/levels/save_manager.gd`: `LEVELS_VERSION = 5`, `RENUMBER_V5`
    (1→1, n→n+9 for 2-55), forgetting the tutorial facts of new 11 and 14 once.
    - It sets `progress/first_stretch_lead` on a migrated save with progress.
    - `func first_stretch_lead() -> int` gives the lowest level of
      2..`FIRST_STRETCH_LAST` with no star while the flag is set, else 0.
    - The flag clears when all of 2-10 have a star, or on a pick in level
      select (`clear_first_stretch_lead()`).
  - `src/menus/title_screen.gd` (Play target and subline) and
    `src/menus/creator_splash.gd` (`route_target()`): prefer
    `first_stretch_lead()` when it is above 0.
  - The thresholds:
    - `TutorialPolicy.FOLLOW_LAST_LEVEL 28`;
    - `HudReveal` Rotate 14, ParChip 14, Score 19, Remove and Rewind 29;
    - `BoardLayout.FLOOR_LAST_EARLY 46`;
    - `GameBoard.CUE_SUFFIX_FROM 32`;
    - `tests/level_verifier.gd` constants;
    - every literal level number in tests, `shots.gd` and `i18n_pseudo.gd`
      (map n → n+9 for n ≥ 2).
- Create: `tests/_scratch_renumber.py`, a throwaway that renames and rewrites
  the files, run with `python3 -I`. Delete it before staging.
- Test: `tests/unit/test_save_manager.gd` (RENUMBER_V5 cases), `tests/unit/test_level_progression_format.gd`, all smokes

**Interfaces:**
- Produces:
  - Levels 2-10 are EMPTY slots until Task 6.2. `LevelManager` and level select
    must tolerate missing files in a non-strict run, as they do today for a
    world being rewritten.
  - `test_level_progression_format` and `verify_levels.gd` treat missing 2-10
    as failures only in a full run. Tasks 6.1 and 6.2 are therefore reviewed
    together before Phase 6 is declared green.

- [ ] **Step 1: Write the failing RENUMBER_V5 tests.**
  - A save at version 4 with stars on 1, 2 and 55 ends with stars on 1, 11 and
    64; `unlocked_through` maps 55→64.
  - The tutorial facts of 11 and 14 are cleared.
  - A migrated save with stars on 1 and 5 leads Play to level 2. After stars
    on 2-10 it leads to the reach again.
- [ ] **Step 2: Implement the migration**, then run the scratch renumber script.
- [ ] **Step 3: Update every threshold and literal.** A grep for the old numbers
  in `tests/`, `screens/` and `src/` must find no stale literal. List the
  greps run.
- [ ] **Step 4: Run** the unit suite and `verify_levels.gd -- world_2`. Expected:
  PASS. `world_1` waits for Task 6.2.
- [ ] **Step 5: Stage** (renames as renames: `git add -A src/levels/data`).

### Task 6.2: Design and verify the nine boards

**Files:**
- Create: `src/levels/data/world_1/level_02.json` to `level_10.json`
- Create: `docs/superpowers/specs/2026-12-17-first-stretch-boards.md`, the nine
  boards as ASCII pictures, each with its intent, best count and proof time.
  This is the owner's sketch review.

**Interfaces:**
- Each board has:
  - `"stars_by": "pieces"`, `"turns": 1`, `"entropy": null`,
    `"auto_pulse": null`, Kin only;
  - grid 3x3 to 6x6;
  - its intent from design Part B;
  - a `"cue"` naming its one new idea, at most 40 characters, starting
    "New: ".
  - A short `"intro"` and `"hint"` per board.
  - A `"tutorial"` (every level has one, spec 15.10). It is not opened on the
    first visit (Task 6.4).
  - A stored `"solution"` that uses exactly the proven best.
- Board 7's intent: the obvious route uses three Kins and a shorter route uses
  two. No first-stretch stored line has a Kin reached by two Emitters'
  streams. `tests/level_verifier.gd` gains the check
  `shared_kin_cells(level) -> Array[Vector2i]` on `stars_by_pieces` levels,
  which must be empty. Board designs keep sharing from being shorter.
- The cues, as my proposal; the builder may tighten them within 40
  characters:
  - 2 "New: tap a Kin to turn it."
  - 3 "New: after up, a tap takes it away."
  - 4 "New: a Barrier stops a stream."
  - 5 "New: exactly the number, no more."
  - 6 "New: two streams can add up."
  - 7 "New: the stock is tight."
  - 8 "New: two Observers, two numbers."
  - 9 "New: a bigger board."
  - 10 "New: the best uses fewer."
  The texts use `Names`-safe spelling: "Kin", "Observer" and "Barrier" are
  proper names.

- [ ] **Step 1: Design each board on paper.** Run it through
  `verify_levels.gd -- --strict` with the fewest-pieces proof (< 60 s each),
  `hint_player.gd` (wins by hints), and `level_slack.gd -- world_1` (no
  surprise static winners).
- [ ] **Step 2: Write the sketch doc** and send it to the owner with
  SendUserFile. Building continues; the owner's notes are applied when they come.
- [ ] **Step 3: Write the catalogs** for every new name, intro, hint, cue and
  caption (six languages).
- [ ] **Step 4: Run** `verify_levels.gd` (all 64), `hint_player.gd` (64 won),
  `test_level_progression_format` (shapes, CUE_LEVELS, the countdown
  exemption), `test_tutorial`, `i18n_extract` (0/0/0). Expected: PASS.
- [ ] **Step 5: Stage.**

### Task 6.3: The waves step and the countdown step

**Files:**
- Modify:
  - `world_1/level_11.json` (old 2): its `"cue"` becomes "New: each wave comes
    from elsewhere.";
  - `level_11.json` to `level_13.json`: `"auto_pulse": null`;
  - `level_14.json` (old 5): `"cue"` "New: each wave has a clock.", with its
    tutorial rewritten to show the countdown (a `point` at `pulse`), the
    intro updated, and `"auto_pulse"` 60 kept;
  - `src/main/game_board.gd` / `src/main/wave_pacer.gd`: the first countdown
    level's wave-1 clock starts at the first edit. This generalizes
    `guide_hold()` from `level.guide` to "the first level of the game with a
    countdown" (`GameTypes.FIRST_COUNTDOWN_LEVEL := 14`).
  - `tests/unit/test_level_progression_format.gd`: the auto_pulse schedule
    exempts 1-13, and 14-31 are 60 s.
- Test: `tests/ui/test_wave_timing_smoke.gd` (the guide hold pass moves to 14), `test_level_progression_format`

**Interfaces:**
- Produces: `GameTypes.FIRST_COUNTDOWN_LEVEL := 14`. `GameBoard.guide_hold()` is
  true on level 14's wave 1 until the first edit, as it is on level 1 today.
  `level.guide` keeps the glow only.

- [ ] **Step 1: Write the failing checks.**
  - The schedule test with the exemption.
  - `_test_guide_hold` on level 14.
  - The cue lengths (≤ 40).
- [ ] **Step 2: Implement and edit the files.** Catalogs.
- [ ] **Step 3: Run** `test_wave_timing_smoke.gd`, `run_tests.gd -- test_level_progression_format test_tutorial`, and `verify_levels.gd`. Expected: PASS.
- [ ] **Step 4: Stage.**

### Task 6.4: Teaching on the first stretch (design Q1, decided a)

**Files:**
- Modify: `src/systems/tutorial_policy.gd`: `at_start()`, `follow_first_visit()`,
  `FIRST_VISIT_PLAIN_LAST`, header.
- Test: `tests/unit/test_tutorial_policy.gd`, `tests/ui/test_board_smoke.gd -- --follow` (the first-visit pass now follows 1, 11, 13, 29 and 35, in place of 1, 2, 4, 20 and 26)

**Interfaces:**
- Produces:
  - On levels 2 to `GameTypes.FIRST_STRETCH_LAST` the first visit opens no
    tutorial (`at_start` returns `SHOW_CUE`) and plays no demo. The demo still
    follows the two-misses rule (Task 5.4) and `follow_at_start`.
  - The first-visit demo runs on level 1, on the waves step 11-13
    (`FIRST_VISIT_PLAIN_LAST` becomes a set
    `FIRST_VISIT_PLAIN: Array[int] = [1, 11, 12, 13]`), and on every level with
    a cue above `FIRST_STRETCH_LAST`.
  - `follow_at_start()` needs `FAILS_TO_FOLLOW_STRETCH := 2` finished misses
    on 2..`FIRST_STRETCH_LAST` (1 elsewhere).

- [ ] **Step 1: Write the failing tests** in `test_tutorial_policy`, one per rule
  above. Run, see them fail. Implement. Run, see them pass.
- [ ] **Step 2: Run** `test_board_smoke.gd -- --follow`. Expected: PASS.
- [ ] **Step 3: Stage.**

### Task 6.5: Server range, landing page, build

**Files:**
- Modify:
  - `services/equilibrium-api/src/schemas.js` (levels 1-64 at ~215 and ~260)
    and its tests;
  - `docs/landing/index.html` (~553-554 "exactly", ~598 "64 levels", ~634
    "1 to 64");
  - `deploy/site` tests and fixtures;
  - `project.godot` `application/config/version` "0.42.0";
  - the Privacy text in the six catalogs, if the game shows it (it does, with
    the age question).
- Test: `cd services/equilibrium-api && npm test`, `cd deploy/site && npm test`

- [ ] **Step 1: Change the range and the texts.** Run both npm suites.
  Expected: PASS.
- [ ] **Step 2: Stage.** Deploy order for the owner: the server first, then the
  site and the game.

---

## Phase 7: Docs and release checks

### Task 7.1: Spec, CLAUDE.md, headers, memory

**Files:**
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`, with
  the amendments of design section 9 dated 2026-12-17 (owner).
- Modify: `docs/superpowers/specs/2026-11-27-simpler-start-design.md:169`,
  `2026-11-30-first-run-clean-board-design.md`, the narrative design's A.8 line.
- Modify: `CLAUDE.md`:
  - the level counts and lists;
  - the gestures, the countdown, "always Pulse", the follow-me numbers and par;
  - the Commands block's "all 55" becomes 64.
- Modify: every changed script's `##` header.

- [ ] **Step 1: Write the amendments.** A grep for "55 levels", "1-55",
  "countdown on every level" and "always Pulse" finds only historical lines
  marked as such.
- [ ] **Step 2: Stage.**

### Task 7.2: Release checks

- [ ] **Step 1: Run every command** in CLAUDE.md's Commands block: unit tests;
  `verify_levels`; `hint_player` (also `--scramble`); every smoke test;
  `i18n_extract`; `i18n_pseudo` (with `--rtl`, `--size 960x540` and
  `--size 390x664`). Expected: every exit code 0.
- [ ] **Step 2: Run** `screens/shots.gd` at 1280x720 and 960x540, and at the
  phone sizes of design C.4 with `--touch`, and `--lang he` at 320x460 and
  390x664. Expected: short by 0. Send the PNGs of levels 1, 2, 5, 10 and 11 to
  the owner.
- [ ] **Step 3: Export a web build** and check it with a screen reader:
  - the level 1 Observer's ready announcement says how to fire;
  - Enter on the Observer fires;
  - P fires.

  `$GODOT --headless --path . --export-release "Web" build/web/index.html`
- [ ] **Step 4: Write the release notes** for the owner: the deploy order
  (server `cycle` and 1-64 first, then site and game), what changed, my calls,
  and what is not checked yet.
