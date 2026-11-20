# Story Phase 1: Names and the Content Note — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player reads and hears the story's names: particles Amplitude / Frequency / Resonance / Decay, board pieces Emitter / Observer / Barrier, worlds Hum / Surge / Feedback / Undertow / Stillness, and the creator splash carries a content note.

**Architecture:** Every new name lives in `src/systems/names.gd` (the 15.20 pattern); `GameTypes` and `LevelManager` delegate to it, and every other script fills names in through `%s`. Internal ids (`red`, `source`, `collector`, `wall`, `GameTypes.CellKind`, level-file keys and values, tutorial tags such as `[red:…]`, debug output) never change. `tests/unit/test_display_names.gd` is extended so that a player text with an old word, or a script that types a new name, fails.

**Tech Stack:** Godot 4.6, GDScript (static typing, no `class_name`), the project's own test runner, JSON catalogs in `locale/`.

**Spec:** `docs/superpowers/specs/2026-11-20-narrative-design.md` (A.9, A.11 rule 4, Part B Phase 1). Read CLAUDE.md sections "Display names", "Languages" and "Conventions" first.

## Global Constraints

- Display names only; internal ids unchanged (spec A.9, 15.20 contract in `names.gd`'s header).
- Particle and board-piece names are proper names: always capitalised, English in all six languages, never passed through `I18n.t()` on their own. World headings ARE translated (`I18n.t(Names.WORLDS[i])`).
- Colour order follows `GameTypes.ParticleType` (RED, BLUE, GREEN, YELLOW) → Amplitude, Frequency, Resonance, Decay; letters A, F, R, D (the same in every language).
- "green band" in any player text becomes "Equilibrium zone" (the existing "the %s zone" convention of `Names.EQUILIBRIUM`).
- The generic word "colour" may stay; only red, blue, green, yellow, source(s), collector(s), wall(s) leave player text.
- Content note, exact English: `This game gently touches on grief and guilt.`
- Every changed English text is translated into nl, he, ru, pl, rm in the same task (`i18n_extract.gd -- --todo CODE`, merge, then `--prune`); `i18n_extract.gd` must end 0/0/0.
- Base: branch `story-spec` (worktree `.claude/worktrees/story-spec`). Spec Part B says story work starts after `portrait-layout` merges to master: before Task 1, merge master into `story-spec` if portrait has landed, and include the portrait sizes in fit checks.
- Unit test command: `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null` (exit code = failures), `GODOT=/Applications/Godot.app/Contents/MacOS/Godot`.

## Review Focus

1. **Longer names in tight places** ("Frequency" vs "Blue", "Observers" vs "Collectors"): the HUD's Observers box, wave preview and wave indicator at 960x540, font scale 2.0 and portrait must still fit → Task 5 runs `test_hud_layout_smoke.gd` and `screens/shots.gd` at both sizes.
2. **A translator translates a proper name** (Russian "Амплитуда"): the name disappears in that language → Task 1 adds `test_i18n::test_story_names_survive_translation`.
3. **Hebrew right to left with Latin names mid-sentence**: punctuation and `%s` order must still read → Task 5 runs `i18n_pseudo.gd -- --rtl` and `shots.gd -- --lang he --size 960x540`.
4. **Wireframe letters**: Emitter cells read `E` + particle letter + arrow and Observer cells `O d/r`; `R` (Resonance) and `D` (Decay) must not be mistaken for anything else drawn there → Task 2 asserts the glyphs in `test_board_visuals.gd`.
5. **Screen-reader descriptions** keep their shape ("Amplitude circle particle, density 5, drifting") and never spell a letter alone → Task 1 asserts `describe_particle()`.

---

### Task 1: The names table and its delegates

**Files:**
- Modify: `src/systems/names.gd` (tables, functions, `##` header usage lines)
- Modify: `src/systems/game_types.gd:154-169` (drop `PARTICLE_TYPE_NAMES`, `PARTICLE_LETTERS`, `PARTICLE_LETTER_KEYS`, `PARTICLE_PHRASES`), `:345-457` (helpers delegate)
- Modify: `src/levels/level_manager.gd:27-29, 54-62` (`WORLD_NAMES` = `Names.WORLDS`; doc comment)
- Modify: `src/debug/debug_overlay.gd:660` (node "Feedback" → "FeedbackLabel") and its lookups in `tests/ui/test_debug_smoke.gd`
- Modify: `locale/{nl,he,ru,pl,rm}.json`
- Test: `tests/unit/test_display_names.gd`, `tests/unit/test_game_types.gd`, `tests/unit/test_i18n.gd:187-220`, `tests/unit/test_autoloads.gd:36-40`, `tests/smoke_autoloads.gd:144`

**Interfaces:**
- Produces (in `Names`):
  - `const PARTICLES: Array[String] = ["Amplitude", "Frequency", "Resonance", "Decay"]`
  - `const PARTICLE_LETTERS: Array[String] = ["A", "F", "R", "D"]`
  - `const PARTICLE_PHRASES: Array[String] = ["Amplitude circle", "Frequency square", "Resonance triangle", "Decay diamond"]` (catalog keys: only the shape word translates)
  - `const EMITTER := "Emitter"`, `EMITTERS := "Emitters"`, `OBSERVER := "Observer"`, `OBSERVERS := "Observers"`, `BARRIER := "Barrier"`, `BARRIERS := "Barriers"`
  - `const WORLDS: Array[String] = ["Hum", "Surge", "Feedback", "Undertow", "Stillness"]`
  - `static func particle(type: int) -> String` ("?" out of range), `particle_letter(type: int) -> String`, `particle_phrase(type: int) -> String` (`I18n.t(PARTICLE_PHRASES[type])`; out of range "? circle" as today)
- `GameTypes.particle_type_name()` and `particle_type_word()` both return `Names.particle(type)` (a proper name is capitalised mid-sentence too); `particle_type_letter()` returns `Names.particle_letter(type)`; `particle_phrase()` returns `Names.particle_phrase(type)`. `particle_type_from_name()` / `particle_type_key()` unchanged.

- [ ] **Step 1: Write the failing tests**

In `test_display_names.gd`: extend `DISPLAY_NAMES` with `"Amplitude", "Frequency", "Resonance", "Decay", "Emitter", "Observer", "Barrier", "Hum", "Surge", "Feedback", "Undertow", "Stillness"`, and add to `test_names_table`:

```gdscript
	assert_eq(Names.PARTICLES, ["Amplitude", "Frequency", "Resonance", "Decay"] as Array[String])
	assert_eq(Names.PARTICLES.size(), GameTypes.PARTICLE_TYPE_COUNT)
	assert_eq(Names.particle(GameTypes.ParticleType.GREEN), "Resonance")
	assert_eq(Names.particle_letter(GameTypes.ParticleType.YELLOW), "D")
	assert_eq(Names.particle(9), "?")
	assert_eq([Names.EMITTER, Names.OBSERVER, Names.BARRIER], ["Emitter", "Observer", "Barrier"])
	assert_eq(Names.WORLDS, ["Hum", "Surge", "Feedback", "Undertow", "Stillness"] as Array[String])
	assert_eq(GameTypes.describe_particle(GameTypes.ParticleType.RED, 5, GameTypes.ParticleState.DRIFTING), "Amplitude circle particle, density 5, drifting")
```

In `test_world_names_do_not_carry_the_working_names`, replace `assert_eq(levels.world_name(5), Names.EQUILIBRIUM)` with `assert_eq(levels.world_name(5), "Stillness")` and `assert_ne(levels.world_name(5), Names.EQUILIBRIUM, "world 5 is no longer the band's name")`. Update `test_autoloads.gd:36-40` and `smoke_autoloads.gd:144` to the new names. In `test_i18n.gd:187-220`, replace the R/B/G/Y expectations with: for every language, `GameTypes.particle_type_letter(t) == Names.PARTICLE_LETTERS[t]`, and `GameTypes.particle_type_name(t) == Names.PARTICLES[t]`. Add:

```gdscript
func test_story_names_survive_translation() -> void:
	# A proper name (Amplitude, Emitter, ...) stays as it is in every catalog value whose key holds it.
	# For each language code in I18n.LANGUAGES except "en", for each catalog key K that contains one of
	# Names.PARTICLES or [EMITTER(S), OBSERVER(S), BARRIER(S)] as a whole word, the value (or every
	# plural form of it) contains the same word. Failure message names language, key and value.
```

- [ ] **Step 2: Run to see them fail**

Run: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_display_names test_game_types test_i18n test_autoloads 2>/dev/null`
Expected: failures on the missing `Names` members and the old world names.

- [ ] **Step 3: Implement the tables and delegates** as in Interfaces. Rename the debug node so the one-source rule (`test_only_the_names_table_spells_a_display_name`) does not trip on `"Feedback"`. Update the `##` headers of `names.gd`, `game_types.gd`'s name-table comment and `level_manager.gd:54-58`.

- [ ] **Step 4: Catalogs.** `i18n_extract.gd -- --todo CODE` for nl, he, ru, pl, rm; translate the four phrase keys (shape word only, the name kept) and the five world headings (one mood word each; never a grief-stage word); merge; `--prune` (drops "Red", "red", "red (letter)", "Red circle", the old world names, …).

- [ ] **Step 5: Run and pass**

Tests elsewhere that assert text built by the delegated helpers ("Red circle", "red", "R") now see the new names: update their expected English in this task (likely `test_attempt_analysis.gd:157-158`, `test_board_visuals.gd:302`, `test_missed_pattern.gd:994`, `test_tutorial.gd:389`), and leave strings written in scripts to Task 2.

Run: the full unit suite, then `$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/smoke_autoloads.gd 2>/dev/null` and `tests/ui/test_debug_smoke.gd`.
Expected: exit 0 each; extract prints 0 unresolved / 0 missing / 0 broken.

- [ ] **Step 6: Commit** — `git add src/systems/names.gd src/systems/game_types.gd src/levels/level_manager.gd src/debug/debug_overlay.gd locale tests && git commit -m "Names: story particle, piece and world names (spec 15.27)"`

---

### Task 2: Every script sentence speaks the new names

**Files:**
- Modify (player strings naming a colour, a source, a collector, a wall or the green band): `src/grid/grid_cell.gd` (126-156, 185, 247-251), `src/grid/grid_manager.gd:201-205`, `src/main/game_board.gd:2251-2255, 4012`, `src/ui/hud.gd` (554-555, 1711-1715), `src/ui/wave_preview.gd` (107-138), `src/ui/wave_indicator.gd` (207, 233), `src/ui/tutorial_player.gd:85-92`, `src/systems/attempt_analysis.gd` (111-118 `KIND_LABELS`, 666-733, 895), `src/menus/level_complete.gd` (698-731, 2584-2588), `src/systems/missed_pattern.gd` (394, 591), `src/systems/hint_planner.gd` (854-863), `src/systems/tutorial_demo.gd` (599-700), `src/systems/game_session.gd:309`, `src/particles/particle.gd` (152, 297), `src/particles/particle_data.gd:99`. Multi-line calls exist; the guard test below is the full inventory.
- Modify: `locale/*.json`
- Test: `tests/unit/test_display_names.gd`; update text assertions in `test_attempt_analysis.gd:147-158`, `test_board_visuals.gd:302-314`, `test_grid_manager.gd:63-65`, `test_robustness.gd:256-258`, `test_session.gd:773-785`, `test_missed_pattern.gd:994`, `tests/ui/test_board_smoke.gd` (993 "Observers:", 1127, 1756)

**Interfaces:**
- Consumes: Task 1's `Names` members.
- Produces: `test_display_names.gd` gains `const OLD_STORY_WORDS: Array[String] = ["red", "blue", "green", "yellow", "source", "sources", "collector", "collectors", "wall", "walls"]` and `static func old_words_in(text: String, words: Array[String] = OLD_WORDS) -> String` (the existing scan, parameterised); Task 3 reuses both.

- [ ] **Step 1: Write the failing guard.** In `test_no_sentence_in_the_scripts_uses_a_working_name`, also scan every non-exempt sentence and display-form one-word literal with `old_words_in(literal, OLD_STORY_WORDS)`; an `INTERNAL_SENTENCES: Dictionary` (path -> literals) may exempt a sentence that is provably never shown (each entry with a comment why). Add to `test_the_scan_finds_whole_words_in_any_case`: `assert_eq(old_words_in("Hit a wall", OLD_STORY_WORDS), "wall")` and `assert_eq(old_words_in("a wallet of redness", OLD_STORY_WORDS), "")`. Add to `test_board_visuals.gd`: an Emitter cell of type GREEN facing right draws `"ER→"` (via `dir_arrow`) and an Observer with 1 of 4 draws `"O 1/4"`.

- [ ] **Step 2: Run to see it fail**

Run: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_display_names test_board_visuals 2>/dev/null`
Expected: one failure line per file:line still writing an old word.

- [ ] **Step 3: Rewrite each reported string** with the name filled in through `%s` from `Names` (e.g. `I18n.t("%s for %s, %d of %d") % [Names.OBSERVER, …]`, `KIND_LABELS` "%s short" / "Hit a %s" / "Wrong %s"); one key per whole sentence; "green band" → `I18n.t("the %s zone") % Names.EQUILIBRIUM`-style templates the file already uses. Wireframe glyphs: `"E%s%s"` and `"O %d/%d"` in `grid_cell.gd:_draw_wireframe`. Debug commands (`src/debug/`) keep the working names.

- [ ] **Step 4: Catalogs** (todo → translate, names kept verbatim → merge → prune), then update the listed tests' expected English.

- [ ] **Step 5: Run and pass** — full unit suite, `i18n_extract.gd` 0/0/0, `tests/ui/test_board_smoke.gd`, `tests/ui/test_full_game.gd`. Expected: exit 0 each.

- [ ] **Step 6: Commit** — `git commit -am "Player texts: Emitter, Observer, Barrier and the wave names (spec 15.27)"` (add any new files explicitly).

---

### Task 3: Level texts

**Files:**
- Modify: `src/levels/data/world_*/level_*.json` — `name`, `intro`, `hint`, `caption`, `caption_touch` in levels 1-11, 13, 16-21, 24, 25 (12, 14, 15, 22, 23 have none). Level 17 "Colour Shift": rewrite its name (e.g. "Note Shift"), intro, hint and four captions around the note cycle Amplitude → Frequency → Resonance → Decay → Amplitude. Tags like `[red:…]`, `[collector:…]`, `[wall:…]` stay; only the words after the colon change.
- Modify: `locale/*.json` (level text keys)
- Test: `tests/unit/test_display_names.gd`, `tests/unit/test_tutorial.gd:389`

**Interfaces:**
- Consumes: Task 2's `OLD_STORY_WORDS` and `old_words_in(text, words)`.

- [ ] **Step 1: Write the failing guard.** In `_scan_level_value` and `test_no_level_text_uses_a_working_name`, also call `old_words_in(..., OLD_STORY_WORDS)` on each text (tags already stripped) and on the loaded `name`, `intro`, `hint`, `plain_caption`. Add `test_note_cycle_is_taught`: level 17's intro contains "Amplitude", "Frequency", "Resonance" and "Decay" in that order.

- [ ] **Step 2: Run to see it fail** — `... run_tests.gd -- test_display_names 2>/dev/null`; expected: failures naming levels and keys.

- [ ] **Step 3: Rewrite the texts.** Names capitalised, never translated; keep each caption's `|` parts and within the tutorial length rule (2-7 words aimed, `test_tutorial.gd`); "green band" → "Equilibrium zone"; levels that teach colour keep teaching it by its name (level 2/3 intros introduce "Amplitude" etc. as the kinds of particle).

- [ ] **Step 4: Catalogs** for every changed level text (todo → translate → merge → prune).

- [ ] **Step 5: Run and pass** — unit suite; `tests/verify_levels.gd` (all 25 pass, 3 stars); `tests/hint_player.gd` (exit 0); `i18n_extract.gd` 0/0/0.

- [ ] **Step 6: Commit** — `git commit -am "Levels: texts use the story names; level 17 teaches the note cycle"`

---

### Task 4: The content note on the creator splash

**Files:**
- Modify: `src/menus/creator_splash.gd` (`LINES` gains a 4th entry, `spoken_text()` template)
- Modify: `locale/*.json`
- Test: `tests/ui/test_splash_smoke.gd`

**Interfaces:**
- Produces: `CreatorSplash.LINES[3] == "This game gently touches on grief and guilt."`; the label is `Line_3`.

- [ ] **Step 1: Write the failing test.** In `test_splash_smoke.gd`, assert `CreatorSplash.LINES.size() == 4`, `LINES[3]` equals the exact text above, `Line_3` is visible, and the announcement (`spoken_text()`) contains it.

- [ ] **Step 2: Run to see it fail** — `$GODOT --headless --path . --script res://tests/ui/test_splash_smoke.gd 2>/dev/null`; expected: the new assertions fail.

- [ ] **Step 3: Add the line** to `LINES` and to `spoken_text()`'s noted template (one more slot; update the note). `_fit()` picks it up by itself.

- [ ] **Step 4: Catalogs** (the new line and the changed template in all five).

- [ ] **Step 5: Run and pass** — the splash smoke test (every size, scale and contrast, portrait sizes included). If 1280x720 at 1.0 can no longer keep the drawing at `ILLUSTRATION_SIDES[0]` (280), change that one expectation to the side it does reach and say why in a comment; every fit check must still pass. Then `i18n_extract.gd` 0/0/0.

- [ ] **Step 6: Commit** — `git commit -am "Splash: content note on grief and guilt (spec 15.27 A.11)"`

---

### Task 5: Docs, tools and the full sweep

**Files:**
- Modify: `tests/i18n_pseudo.gd:864-876` (allowed words: the seven proper names; world headings are translated, so not allowed)
- Modify: `docs/landing/index.html:264, 267` (Emitter, Observer)
- Modify: `CLAUDE.md` (Overview names line; the Languages "Proper names stay" bullet gains the particle and piece names; world names), `README.md` if it lists world or colour names
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` 15.20 world-name lines → a note pointing to 15.27

- [ ] **Step 1: Update the files above.**

- [ ] **Step 2: Run the sweep.** Each must exit 0 (shots: every region "short by 0"):
  - `tests/run_tests.gd`
  - `tests/verify_levels.gd`, `tests/hint_player.gd`
  - `tests/i18n_extract.gd`; `tests/i18n_pseudo.gd`, `-- --rtl`, `-- --size 960x540`
  - `tests/ui/test_board_smoke.gd`, `test_hud_layout_smoke.gd`, `test_menus_smoke.gd`, `test_full_game.gd`, `test_splash_smoke.gd`, `test_language_smoke.gd`, `test_touch_hints_smoke.gd`, `test_debug_smoke.gd`
  - `screens/shots.gd`, `-- --size 960x540`, `-- --lang he --size 960x540`, `-- --touch --size 960x540`
  - `cd deploy/site && npm test` (landing page served by the Worker)

- [ ] **Step 3: Commit** — `git commit -am "Docs and tools: story names (spec 15.27 Phase 1)"`
