# Dark Stage, Phase 1 (the board and its actors) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The board takes the landing page's dark stage. Cells become dark glass and operators become glass pills that fill with light and show an aura when they act. Particles get a light core, Emitters breathe and Observers fill with light. The board reflects on a floor. The board's existing flashes, red alarms and shake are softened.

**Architecture:** This is the hybrid drawing of the design spec (section 5):
- `EntropyBackdrop` draws the static stage in its one shader on every level.
- Actors stay the existing nodes and draw their light as additive quads, using small gradient textures made in code.
- A new `BoardReflection` node draws the actors again, mirrored.
- All timing rules live in one pure script, `StageLight`, which the unit tests pin.

**Tech Stack:** Godot 4.6, GDScript, GL Compatibility (web, single-threaded). The test runner is `tests/run_tests.gd`, and the smoke tests run with `--script`.

**Spec:** `docs/superpowers/specs/2026-11-20-game-look-design.md` (sections 7, 10, 11, 12), ruling 15.26 in `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`, and visual style spec section 9.

## Global Constraints

- Presentation only. No change to `src/systems/`, `src/operators/operator_base.gd` and subclasses, `grid_manager.gd`, `particle_data.gd`, `level_data.gd`, the event log or any level file.
- Layout does not change: positions, sizes, focus order and the compact and upright layouts stay the same. `test_hud_layout_smoke.gd` passes unchanged.
- `LIGHT_EASE_MIN` = 0.5 s. No light rises from 0 to full or falls from full to 0 in less than that. An operator light rises over 0.5 s and falls over 0.8 s.
- Glow, auras, halos, trails, grain and the reflection are off in high contrast and under reduced motion. The fill of a lit pill and the Observer fill stay in every mode.
- No red in any board effect. No screen shake.
- Particles keep their shapes, patterns, sizes and state cues (spec 14.3): the halo shows density (none at density 1), Dense uses a ring where there is no glow, and the trail marks Excited only.
- Operators keep their symbol, their facing arrow (at least 3:1 against the cell) and the game's colours (`ThemePalette.operator_color()`).
- Phones: no per-pixel loop in any shader, no `SubViewport`, no `hint_screen_texture`. Light is additive quads with textures of at most 128 px.
- Tokens: Phase 1 adds new tokens only. It does not change the value of `accent`, `action.primary`, `action.pulse`, `text.primary`, `bg.base`, `gauge.order` or `gauge.chaos` (spec section 10, "Tokens per phase").
- Never edit `addons/`. Static typing everywhere. Use `const X := preload(...)` and no `class_name`. Every script opens with a `##` header that is kept up to date.
- Every text the player reads or hears goes through `I18n` into every catalog. This plan adds no new text. If a task adds one, run `i18n_extract.gd -- --todo CODE` for every language in `I18n.LANGUAGES`.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

`GODOT=/Applications/Godot.app/Contents/MacOS/Godot` in every command below.

## Review Focus

1. **Rewind while lights show.** `GameBoard.rewind()` swaps in a new session. No operator aura, Observer glow or reflection stays lit afterwards, and none jumps off in one frame (fade like `CrystalField.fade_out()`). Tested in Task 4.
2. **A setting changes mid-replay.** High contrast or reduced motion is switched on while an aura shows. The aura, halo, trail, grain and reflection hide at once and the pill fill stays. Tested in Task 9.
3. **Fast replay speed.** At the fastest cascade speed many operators act within one light's lifetime. Lights run on real seconds and are not sped up, and the light budget still holds on level 25. Tested in Task 9.
4. **Small cells.** Upright cells go down to `UiStyle.PORTRAIT_MIN_CELL` (24 px), and the tutorial demo boards and tray buttons are smaller still. The pill, symbol and facing arrow draw without errors, and the arrow keeps 3:1. Tested in Task 4.
5. **The ghost, the lifted operator and the tray** share `draw_operator()`. They must draw unlit (no aura, `lit` 0) and keep their current alpha rules. Tested in Task 4.

---

### Task 1: Stage tokens and the light constant

**Files:**
- Modify: `src/ui/ui_style.gd` (token tables near lines 94-160, constants near line 365, `CONTRAST_PAIRS` near line 210)
- Modify: `src/ui/theme_palette.gd` (`grid_line()` near line 130, new getters)
- Test: `tests/unit/test_ui_style.gd`

**Interfaces:**
- Produces:
  - `UiStyle.LIGHT_EASE_MIN: float = 0.5`
  - tokens in both `TOKENS_NORMAL` and `TOKENS_HIGH_CONTRAST`: `&"board.bg"`, `&"board.grid"`, `&"surface.glass"`, `&"glass.highlight"`, `&"light.solus"`, `&"stage.fill"`, `&"stage.chaos"`, `&"stage.muted"`
  - `ThemePalette.board_background() -> Color`, `ThemePalette.solus() -> Color`, `ThemePalette.stage_chaos() -> Color`, `ThemePalette.stage_muted() -> Color`
  - `ThemePalette.grid_line()` now reads `&"board.grid"`

**Token values** (normal / high contrast):

| Token | Normal | High contrast |
|---|---|---|
| `board.bg` | `#030304` | `#000000` |
| `board.grid` | `#1a1a3a` | `#3a3a6a` (the current `GameTypes` values) |
| `surface.glass` | `Color(1, 1, 1, 0.05)` | `#0b0b0b` (opaque) |
| `glass.highlight` | `Color(1, 1, 1, 0.16)` | `Color(1, 1, 1, 0)` |
| `light.solus` | `#fff4e0` | `#ffffff` |
| `stage.fill` | `#e8c48a` (candidate) | `#ffffff` |
| `stage.chaos` | `#b9a0ff` (candidate) | `#d8c8ff` |
| `stage.muted` | `#8f979c` | `#a6a6a6` |

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_light_ease_min_is_half_a_second() -> void:
	assert_eq(UiStyle.LIGHT_EASE_MIN, 0.5)

func test_stage_tokens_exist_in_every_mode() -> void:
	for token: StringName in [&"board.bg", &"board.grid", &"surface.glass", &"glass.highlight",
			&"light.solus", &"stage.fill", &"stage.chaos", &"stage.muted"]:
		assert_true(UiStyle.TOKENS_NORMAL.has(token), String(token))
		assert_true(UiStyle.TOKENS_HIGH_CONTRAST.has(token), String(token))

func test_stage_graphics_meet_three_to_one_on_the_board() -> void:
	for mode: StringName in [&"normal", &"high_contrast"]:
		for token: StringName in [&"light.solus", &"stage.fill", &"stage.chaos", &"stage.muted"]:
			assert_true(UiStyle.contrast_ratio(_tok(mode, token), _tok(mode, &"board.bg")) >= 3.0, String(token))

func test_stage_chaos_is_not_red() -> void:
	var hue: float = UiStyle.TOKENS_NORMAL[&"stage.chaos"].h * 360.0
	assert_true(hue > 200.0 and hue < 330.0, "violet, not red (%.0f)" % hue)
```

`_tok(mode, token)` is a small helper reading the right table. Use whatever helper `test_contrast_pairs_pass_in_every_mode` already uses, if one exists. Also add `&"stage.fill"` and `&"stage.chaos"` to `CHROME_ACCENTS`, so the existing ΔE/hue tests (`test_chrome_accents_are_far_from_board_colours_in_every_vision_mode`, `test_saturated_chrome_accents_have_their_own_hue`) cover them. Add `[&"light.solus", &"board.bg", 3.0]`, `[&"stage.fill", &"board.bg", 3.0]` and `[&"stage.chaos", &"board.bg", 3.0]` to `CONTRAST_PAIRS`.

- [ ] **Step 2: Run the tests and see them fail**

Run: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_ui_style 2>/dev/null`
Expected: FAIL. `LIGHT_EASE_MIN` and the tokens do not exist yet.

- [ ] **Step 3: Add the constant, the tokens, the pairs and the getters**

If `stage.fill` or `stage.chaos` fails the ΔE/hue tests:
- Adjust lightness first, then hue.
- If warm gold cannot pass next to Kin amber and the yellow particle, set `stage.fill` to the `light.solus` value. This is the spec's fallback.

Record the final values in the visual style spec, section 3.1 (Task 10). `COLOR_BLIND_OVERRIDES` may add entries for these two tokens only.

- [ ] **Step 4: Run the tests and see them pass**

Run: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_ui_style 2>/dev/null`
Expected: exit code 0.

- [ ] **Step 5: Commit**

```bash
git add src/ui/ui_style.gd src/ui/theme_palette.gd tests/unit/test_ui_style.gd
git commit -m "Dark Stage: stage tokens and LIGHT_EASE_MIN"
```

---

### Task 2: StageLight, the pure timing rules

**Files:**
- Create: `src/ui/stage_light.gd` (`extends RefCounted`, no scene tree)
- Test: `tests/unit/test_stage_light.gd`

**Interfaces:**
- Consumes: `UiStyle.LIGHT_EASE_MIN`.
- Produces:
  - `const RISE_SECONDS: float = 0.5`, `const FALL_SECONDS: float = 0.8`
  - instance: `var level: float` (0..1), `func hit() -> void`, `func step(delta: float) -> void`, `func is_lit() -> bool` (level > 0), `func fade_out() -> void` (stops rising and falls from where it is), `func reset() -> void` (level 0 at once, for a freshly built board only)
  - `static func envelope(t: float, duration: float) -> float`: the alpha (0..1) of a one-shot effect at time `t`. It rises linearly to 1 over `LIGHT_EASE_MIN`, holds, then falls to 0 over `LIGHT_EASE_MIN` by `effect_seconds(duration)`.
  - `static func effect_seconds(duration: float) -> float`: `maxf(duration, 2.0 * UiStyle.LIGHT_EASE_MIN)`
  - `static func observer_fill(delivered: int, required: int) -> float`: `clampf(delivered / required, 0, 1)`, and 1.0 when `required <= 0`
  - `static func reflection_shown(portrait: bool, high_contrast: bool, reduced: bool, room_px: float, cell_px: float) -> bool`: true only when not portrait, not high contrast, not reduced, and `room_px >= cell_px * 0.5`
  - `static func breath(time_sec: float) -> float`: 0..1, period 6.0 s (the Emitter orb)

How an instance behaves: `hit()` sets it rising. `step()` raises `level` by `delta / RISE_SECONDS` while rising until it reaches 1, then lowers it by `delta / FALL_SECONDS`. A `hit()` while it is falling makes it rise again from the current level, with no dip.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_rises_over_half_a_second() -> void:
	var light: StageLight = StageLight.new()
	light.hit(); light.step(0.25)
	assert_almost_eq(light.level, 0.5, 0.01)
	light.step(0.25)
	assert_almost_eq(light.level, 1.0, 0.01)

func test_falls_over_point_eight_after_full() -> void:
	var light: StageLight = StageLight.new()
	light.hit(); light.step(0.5); light.step(0.4)
	assert_almost_eq(light.level, 0.5, 0.01)
	light.step(0.4)
	assert_false(light.is_lit())

func test_second_hit_never_dips() -> void:
	var light: StageLight = StageLight.new()
	light.hit(); light.step(0.5); light.step(0.2)
	var before: float = light.level
	light.hit(); light.step(0.05)
	assert_true(light.level > before)

func test_no_frame_rate_makes_it_faster() -> void:
	for dt: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0]:
		var light: StageLight = StageLight.new()
		light.hit()
		var t: float = 0.0
		while light.level < 1.0 and t < 2.0:
			light.step(dt); t += dt
		assert_true(t >= UiStyle.LIGHT_EASE_MIN - dt)

func test_envelope_rises_and_falls_slowly() -> void:
	assert_eq(StageLight.envelope(0.0, 0.45), 0.0)
	assert_almost_eq(StageLight.envelope(0.25, 0.45), 0.5, 0.01)
	assert_eq(StageLight.effect_seconds(0.45), 1.0)
	assert_eq(StageLight.envelope(1.0, 0.45), 0.0)
	assert_almost_eq(StageLight.envelope(0.75, 0.45), 0.5, 0.01)

func test_observer_fill() -> void:
	assert_eq(StageLight.observer_fill(0, 4), 0.0)
	assert_eq(StageLight.observer_fill(2, 4), 0.5)
	assert_eq(StageLight.observer_fill(9, 4), 1.0)
	assert_eq(StageLight.observer_fill(0, 0), 1.0)

func test_reflection_rule() -> void:
	assert_true(StageLight.reflection_shown(false, false, false, 40.0, 64.0))
	assert_false(StageLight.reflection_shown(true, false, false, 400.0, 64.0))
	assert_false(StageLight.reflection_shown(false, true, false, 400.0, 64.0))
	assert_false(StageLight.reflection_shown(false, false, true, 400.0, 64.0))
	assert_false(StageLight.reflection_shown(false, false, false, 31.0, 64.0))

func test_fade_out_only_gets_weaker() -> void:
	var light: StageLight = StageLight.new()
	light.hit(); light.step(0.3)
	var before: float = light.level
	light.fade_out(); light.step(0.05)
	assert_true(light.level < before and light.level > 0.0)
```

- [ ] **Step 2: Run them and see them fail**

Run: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_stage_light 2>/dev/null`
Expected: FAIL. The script does not exist yet.

- [ ] **Step 3: Implement `src/ui/stage_light.gd` with the interface above**

- [ ] **Step 4: Run the tests and see them pass**

Same command. Expected: exit code 0.

- [ ] **Step 5: Commit**

```bash
git add src/ui/stage_light.gd src/ui/stage_light.gd.uid tests/unit/test_stage_light.gd tests/unit/test_stage_light.gd.uid
git commit -m "Dark Stage: StageLight timing rules"
```

---

### Task 3: Light textures

**Files:**
- Create: `src/ui/light_textures.gd` (`extends RefCounted`, static functions with a static cache)
- Test: `tests/unit/test_light_textures.gd`

**Interfaces:**
- Produces:
  - `const SIZE: int = 128`
  - `static func aura(op_type: int) -> Texture2D`: one texture per `GameTypes.OpType`, made once with an `Image` and `ImageTexture.create_from_image()` and cached. Shapes, in white with alpha (the caller tints it):
    - ADDER (Kin): soft drops on a ring, brighter towards the centre ("gathers").
    - SUBTRACTOR (Tide): curved streaks pulled back towards the centre.
    - MULTIPLIER (Echo): two or three concentric rings.
    - DIVIDER (Prism): narrow rays from the centre.
  - `static func halo() -> Texture2D`: a soft radial falloff
  - `static func additive_material() -> CanvasItemMaterial`: shared, `blend_mode = BLEND_MODE_ADD`

Draw each picture as you see fit (spec section 13 leaves it to the builder). The rules: every pixel's alpha is 0 on the outer edge, there is no hard edge, and the texture stays at 128 px.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_every_operator_has_an_aura() -> void:
	for op: int in [GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR, GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER]:
		var tex: Texture2D = LightTextures.aura(op)
		assert_eq(tex.get_size(), Vector2(128, 128))
		var image: Image = tex.get_image()
		assert_eq(image.get_pixel(0, 64).a, 0.0)
		assert_eq(image.get_pixel(64, 0).a, 0.0)

func test_textures_are_cached() -> void:
	assert_same(LightTextures.aura(GameTypes.OpType.ADDER), LightTextures.aura(GameTypes.OpType.ADDER))
	assert_same(LightTextures.halo(), LightTextures.halo())

func test_halo_fades_from_the_centre() -> void:
	var image: Image = LightTextures.halo().get_image()
	assert_true(image.get_pixel(64, 64).a > image.get_pixel(96, 64).a)
	assert_eq(image.get_pixel(127, 64).a, 0.0)

func test_material_adds() -> void:
	assert_eq(LightTextures.additive_material().blend_mode, CanvasItemMaterial.BLEND_MODE_ADD)
```

If `test_base.gd` has no `assert_same`, use `assert_true(a == b)`.

- [ ] **Step 2: Run and see them fail**: `... -- test_light_textures`
- [ ] **Step 3: Implement `src/ui/light_textures.gd`**
- [ ] **Step 4: Run and see them pass**: same command, exit code 0
- [ ] **Step 5: Commit**: `git add src/ui/light_textures.gd* tests/unit/test_light_textures.gd*` and commit with the message "Dark Stage: aura and halo textures"

---

### Task 4: Operators as glass pills that light up

**Files:**
- Modify: `src/operators/operator_view.gd` (all of it, 157 lines)
- Modify: `src/main/game_board.gd`: `view.pop()` near line 1066, and `view.flash(Color.WHITE)` in `_show_operate()` near line 3728. Also the rewind path, which goes through `GameBoard.rewind()` and `_history`.
- Modify: `src/ui/operator_tray.gd` only if it calls `draw_operator()` with positional arguments that move
- Test: `tests/unit/test_board_visuals.gd`

**Interfaces:**
- Consumes: `StageLight` (Task 2), `LightTextures.aura()` / `additive_material()` (Task 3), and the tokens `surface.glass`, `glass.highlight` and `light.solus` (Task 1).
- Produces:
  - `static func draw_operator(canvas: CanvasItem, rect: Rect2, p_type: int, p_dir: Vector2i, alpha: float = 1.0, p_selected: bool = false, p_wireframe: bool = false, lit: float = 0.0) -> void` (adds `lit` last, so existing callers keep working)
  - `func light_up() -> void` (replaces `flash()`): calls `_light.hit()` and starts `_process`
  - `func appear() -> void` (replaces `pop()`): alpha fades from 0 to 1 over `LIGHT_EASE_MIN`, with no scale. Also under reduced motion.
  - `func fade_light() -> void`: `_light.fade_out()`. The board calls it on every view when it rewinds.
  - `func light_level() -> float`, `func aura_visible() -> bool`
  - a child `Node2D` named `"Aura"` with `LightTextures.additive_material()`. It draws `LightTextures.aura(op_type)`, tinted by `ThemePalette.operator_color(op_type)`, at alpha `light_level()`, over 2.4 x the cell. It is visible only when `light_level() > 0` and the board is neither in high contrast nor under reduced motion.

How the pill looks:
- A capsule whose long axis follows `p_dir`, vertical when `p_dir` is zero. It is 0.86 of the cell long and 0.56 wide.
- Idle: a glass fill (`surface.glass`), the operator colour at about 35 % alpha along the bottom or trailing half, a `glass.highlight` line along its top edge, and the symbol in white.
- Lit: it blends towards a gradient running from `light.solus` at the leading end to the operator colour, with the amount set by `lit`. The symbol turns dark (`board.bg`) once `lit > 0.5`.
- Facing: a chevron at the leading end in white with a dark outline. Keep today's `draw_arrow_head()` pair, which is already 3:1.
- Selected: a 2-3 px white outline as today.
- High contrast: an opaque pill in the operator colour at 55 %, with a white edge, as today.
- Wireframe: unchanged.

Rewind: `GameBoard.rewind()` calls `fade_light()` on every operator view that is lit, before or as it swaps in the session. A view that is removed and recreated starts unlit, which is fine because the old one was not lit.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_light_up_rises_and_falls() -> void:
	var view: OperatorView = OperatorView.new()
	add_child_autofree(view)  # or the base class's equivalent
	view.light_up(); view._process(0.5)
	assert_almost_eq(view.light_level(), 1.0, 0.01)
	view._process(0.8)
	assert_eq(view.light_level(), 0.0)

func test_appear_fades_in_without_scaling() -> void:
	var view: OperatorView = OperatorView.new()
	add_child_autofree(view)
	view.appear(); view._process(0.25)
	assert_almost_eq(view.modulate.a, 0.5, 0.05)
	assert_eq(view.scale, Vector2.ONE)

func test_no_aura_in_high_contrast_or_reduced_motion() -> void:
	# set each setting through the scratch settings file (as other tests do),
	# light_up(), step 0.3 s: aura_visible() is false, light_level() > 0

func test_draw_operator_at_small_sizes_and_unlit_defaults() -> void:
	# draw on a scratch Control at 24, 16 and 10 px with every type and
	# direction, lit 0 and 1: no engine error (the base fails on any error)

func test_fade_light_never_cuts() -> void:
	# light_up(), step 0.3, fade_light(), step 1/60: still lit, lower than before
```

Write the last three bodies the way existing tests in `test_board_visuals.gd` set up settings and scratch nodes.

- [ ] **Step 2: Run and see them fail**: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_board_visuals 2>/dev/null`
- [ ] **Step 3: Rewrite `operator_view.gd`, update its `##` header, and change the board's call sites** (`pop()` -> `appear()`, `flash(Color.WHITE)` -> `light_up()`, `fade_light()` in rewind). Remove `FLASH_SECONDS` and `POP_SECONDS`.
- [ ] **Step 4: Run the tests and see them pass**: the same command, then `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_rewind_smoke.gd 2>/dev/null`. Both must exit 0. A smoke check that asserted the old flash or pop is updated to the new names, with the same meaning.
- [ ] **Step 5: Commit**: "Dark Stage: operators as glass pills with auras"

---

### Task 5: Glass cells, Emitters, Observers, cursor and the plate

**Files:**
- Modify: `src/grid/grid_cell.gd`: `_draw()` near line 221, `_draw_wall`, `_draw_source`, `_draw_collector`, and `flash()` near line 201
- Modify: `src/main/game_board.gd`: `_draw_frame()` near line 1889, the cursor drawing in the Overlay's draw function (find it from the `## |- Overlay keyboard cursor` header line 22), and `_show_collect()` near line 3650
- Test: `tests/unit/test_board_visuals.gd`, `tests/ui/test_board_smoke.gd`

**Interfaces:**
- Consumes: `StageLight.observer_fill()` and `breath()` (Task 2), `LightTextures.halo()` (Task 3), and the Task 1 tokens.
- Produces:
  - `GridCell.observer_light() -> float`. This is the Observer's shown fill. It eases towards `observer_fill(delivered, required)` at no more than 1 / `LIGHT_EASE_MIN` per second, and jumps there under reduced motion.
  - `GridCell.collected() -> void` replaces `flash(ThemePalette.good())`. It only nudges the eased fill. There is no flash.
  - `GridCell.refused() -> void` replaces `flash(ThemePalette.danger())`. It belongs to Task 7, but declare it here as an empty stub so the board compiles.
  - `GridCell.flash()` is removed.

How each part looks:
- **Cell:** `board.bg` under it. Inset by 7 % of the cell, a rounded square with radius 16 % of the cell: a `surface.glass` fill, a `glass.highlight` gradient on its top 20 %, and a 1 px `board.grid` edge. The full-cell `grid_line()` rectangle goes. In high contrast: an opaque `surface.cell` fill and a 2 px `board.grid` edge.
- **Wall:** solid `surface.wall` with no glass highlight, so it reads differently from glass.
- **Emitter (source):** the arrow, particle icon and count stay. Behind them, an orb in the particle colour with a `LightTextures.halo()` glow whose alpha is `0.25 + 0.15 * breath(t)`. In high contrast and under reduced motion there is no glow and the orb stands still.
- **Observer (collector):** the accepted types and counts stay. A ring in `light.solus` that fills clockwise up to `observer_light()`. At 1.0 it gets a halo, but not in high contrast or under reduced motion.
- **Cursor:** a rounded ring in `focus.ring`, drawn inside the inset, with a soft `light.solus` halo. In high contrast: a 3 px ring and no halo.
- **`_draw_frame()`:** no chamfered plate and no ticks in the normal look. In high contrast: a 2 px `line.board` rectangle around the grid, so the board's edge still reads.

- [ ] **Step 1: Write the failing tests**
  - `test_observer_light_eases_and_jumps_under_reduced_motion`: deliver 2 of 4, `_process(0.25)`. The fill is between 0 and 0.5. Under reduced motion it is 0.5 at once.
  - `test_cells_have_no_flash_method`: `assert_false(GridCell.new().has_method("flash"))` (free the node).
  - In `test_board_smoke.gd`: on level 1, after a collect, the Observer cell's `observer_light()` rises over several steps and never jumps by more than `delta / LIGHT_EASE_MIN + 0.01` in one step.
- [ ] **Step 2: Run them and see them fail**: run `test_board_visuals` and `tests/ui/test_board_smoke.gd`.
- [ ] **Step 3: Implement it.** Update the `##` headers of `grid_cell.gd` and the board's layer list.
- [ ] **Step 4: Run them and see them pass**, plus `tests/ui/test_hud_layout_smoke.gd` (exit 0, no layout change).
- [ ] **Step 5: Commit**: "Dark Stage: glass cells, breathing Emitters, Observers that keep light"

---

### Task 6: Particle core, halo and trail

**Files:**
- Modify: `src/particles/particle.gd`: `draw_icon()` near line 277 (the halo near 305-315 and the Excited trail near 317) and the header
- Test: `tests/unit/test_board_visuals.gd`

**Interfaces:**
- Consumes: `LightTextures.halo()` and `additive_material()`.
- Produces:
  - `static func core_radius(shape_radius: float) -> float`: `shape_radius * 0.22`, at least 1.5 px
  - `static func trail_copies(p_state: int, is_reduced: bool, is_high_contrast: bool) -> int`: 5 for Excited when neither flag is set, 0 otherwise
  - `glow_alpha()`, `halo_alpha()` and `dense_ring()` stay unchanged. Their existing tests must keep passing.

How it looks:
- **Core:** a `light.solus` disc of `core_radius()` at the centre. It is drawn in every mode, because it is not glow. In high contrast it is outlined in `board.bg` so it never blends into the pattern.
- **Halo:** where `halo_alpha() > 0.01`, the two `draw_circle` calls become one `LightTextures.halo()` quad, tinted by the particle colour, at the same alpha and the same reach. If `draw_icon()` draws on a canvas that has no additive material (icons in the HUD wave preview), it uses the texture with normal blending.
- **Trail:** `trail_copies()` halo quads spaced back along `trail_dir`, with alpha falling off to 0. This replaces the current Excited trail drawing and keeps its meaning.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_every_particle_has_a_core() -> void:
	assert_almost_eq(Particle.core_radius(20.0), 4.4, 0.01)
	assert_eq(Particle.core_radius(2.0), 1.5)

func test_only_excited_has_a_trail() -> void:
	assert_eq(Particle.trail_copies(GameTypes.ParticleState.EXCITED, false, false), 5)
	assert_eq(Particle.trail_copies(GameTypes.ParticleState.DRIFTING, false, false), 0)
	assert_eq(Particle.trail_copies(GameTypes.ParticleState.EXCITED, true, false), 0)
	assert_eq(Particle.trail_copies(GameTypes.ParticleState.EXCITED, false, true), 0)
```

- [ ] **Step 2: Run them and see them fail**: run `test_board_visuals`.
- [ ] **Step 3: Implement it.** Update the header's DENSITY AND WEIGHT section to describe the core and the textured halo.
- [ ] **Step 4: Run them and see them pass**, plus `tests/ui/test_board_smoke.gd` and the wave preview (`tests/ui/test_wave_timing_smoke.gd`).
- [ ] **Step 5: Commit**: "Dark Stage: particles carry a light core"

---

### Task 7: Softened existing effects

**Files:**
- Modify: `src/main/game_board.gd`:
  - `SHAKE_SECONDS` and `_shake_*` near lines 312 and 475-481 and 4237-4242, and their use at line 1848
  - the ending flash near line 3982
  - `_show_flash()` near line 4187 and its `_process` part near line 4246
  - `_show_lost()` near line 3660
  - the reduced-motion `EFFECT_FLASH` near line 3606
- Modify: `src/particles/particle_spawner.gd`: `add_effect()`, `add_fragment()` and `_draw_effects()`
- Modify: `src/grid/grid_cell.gd`: `refused()` (declared in Task 5)
- Test: `tests/unit/test_board_visuals.gd`, `tests/ui/test_board_smoke.gd`, `tests/ui/test_full_game.gd` (its Overlord failure check)

**Interfaces:**
- Consumes: `StageLight.envelope()` and `effect_seconds()`, and `ThemePalette.stage_chaos()` and `stage_muted()`.
- Produces:
  - `ParticleSpawner.effect_alpha(effect: Dictionary) -> float`: equals `StageLight.envelope(effect.age, effect.duration)`. Every effect's colour alpha is multiplied by it.
  - `add_effect()` stores `duration = StageLight.effect_seconds(duration)`, and an effect's age advances in real seconds, not scaled by `time_scale`. Effect motion (spiral, shards, rings) may still use `time_scale` for its shape, but not for its light.
  - `GridCell.refused()`: over `LIGHT_EASE_MIN` the cell darkens (a `board.bg` overlay at 40 %) and a small ✕ in `stage.muted` appears. Both fade out over `FALL_SECONDS`.
  - `GameBoard.SHAKE_SECONDS` is removed.

What changes:
- **Endings:** Overlord uses `ThemePalette.stage_chaos()` instead of `GameTypes.COLOR_OVERLOAD`, with no shake. Basis keeps `COLOR_STASIS`, a grey that is not an alarm.
- **`_show_flash()`:** the full-screen tint rises from 0 to its alpha over `LIGHT_EASE_MIN` and then holds. It no longer starts at 0.5 and settles. Its peak is 0.18. The label plate uses `UiStyle.panel_box(&"note")` as today (Phase 2 restyles it).
- **`_show_lost()`:** `EFFECT_LOST` and the "lost" text use `stage_muted()` instead of `danger()`, and `cell.flash(danger)` becomes `cell.refused()`.
- **Reduced motion:** the per-cell `EFFECT_FLASH` highlight keeps its place and colour, but now runs on the envelope, at least 1.0 s.
- **Placing an operator:** done in Task 4 (`appear()`).
- **Other red on the board:** `_draw_paths` near line 3290-3390 and the preview near line 4324 use `danger()` for planning marks (blocked paths). These are static marks, not effects, so they keep their colour in Phase 1. Note them in the plan's notes for Phase 2's token review.

- [ ] **Step 1: Write the failing tests**
  - `test_effects_never_rise_faster_than_light_ease_min`: for every `EFFECT_*` kind, `add_effect(kind, ..., 0.12)`. Then step the spawner with a 1/60 s delta and record `effect_alpha()`. No step raises it by more than `(1/60) / LIGHT_EASE_MIN + 0.001`. It reaches 0 only after at least 1.0 s.
  - `test_effects_ignore_replay_speed_for_light`: with `time_scale = 4.0`, the alpha after 0.25 s is still about 0.5.
  - `test_board_has_no_shake`: `assert_false("SHAKE_SECONDS" in GameBoard)`. Use `GameBoard.get_script_constant_map()` on the preloaded script.
  - `test_overlord_ending_is_not_red` in `tests/ui/test_board_smoke.gd`: force an Overlord end the way `test_full_game.gd` does. The flash colour's hue is not within 20° of red, and the board's position offset stays `Vector2.ZERO` for 0.5 s.
  - `test_lost_particle_is_not_red` in `tests/ui/test_board_smoke.gd`: after a rejected particle, every effect colour from `effects_of(EFFECT_LOST)` equals `ThemePalette.stage_muted()` in RGB.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement it.** Update the `##` headers of `game_board.gd` (it describes the flash and shake) and `particle_spawner.gd`.
- [ ] **Step 4: Run them and see them pass**, plus `tests/ui/test_full_game.gd` and `tests/ui/test_rewind_smoke.gd`. A check that measured the old flash timing is changed to the new rule. Its meaning stays (the ending is shown, then the result opens).
- [ ] **Step 5: Commit**: "Dark Stage: no red flash, no shake, no pop; effects ease in"

---

### Task 8: The stage behind every level, and the floor reflection

**Files:**
- Modify: `src/ui/entropy_backdrop.gd` (all of it, 274 lines: the shader string, `configure()`, `is_active()`, `apply_theme()` and the header)
- Create: `src/ui/board_reflection.gd` (`extends Node2D`)
- Modify: `src/main/game_board.gd`: `_build_ui()` near line 1440 (add `BoardReflection` after `BoardFrame`), the layout code that sets `_origin` and `_cell_size` (feed the reflection its rect and the room below), and the view refresh (feed it the operator views, sources and collectors)
- Test: `tests/ui/test_atmosphere_smoke.gd`, `tests/ui/test_board_smoke.gd`

**Interfaces:**
- Consumes: `StageLight.reflection_shown()`, `OperatorView.draw_operator(..., lit)` and `light_level()`, `GridCell.observer_light()`, and the Task 1 tokens.
- Produces:
  - `EntropyBackdrop.configure(entropy)`: the node is **always visible**. The entropy patterns are on only for an enabled entropy level.
  - `EntropyBackdrop.is_active() -> bool` now means "the entropy patterns are on". It no longer means visibility.
  - `EntropyBackdrop.stage_shown() -> bool`: visible and the stage term is on
  - `EntropyBackdrop.set_floor(y_px: float) -> void`: the top of the floor band (the board's bottom edge)
  - shader uniforms: `stage_on` (bool), `entropy_on` (bool), `floor_y`, `grain_on` (bool), `stage_tint` (`board.bg`), `floor_tint` (`light.solus`)
  - `BoardReflection.update_board(origin: Vector2, cell_size: float, grid_size: Vector2i, room_px: float) -> void`
  - `BoardReflection.shown() -> bool`

The stage term in the shader is cheap. There are no loops, and every term is a closed form of `UV`:
- a dark base, `stage_tint`;
- a faint violet radial tint centred at (0.5, 0.38) with radius 0.6, peak alpha 0.18, using `stage.chaos` at low alpha;
- a vignette;
- below `floor_y`, a warm band that fades out over one cell height, at `floor_tint` with alpha 0.035;
- grain: a one-line hash of `FRAGCOORD.xy`, which does not change over time, at alpha 0.03, only when `grain_on`.

The entropy patterns draw on top exactly as today when `entropy_on`.

Per mode:
- High contrast: `stage_on` off (flat `bg.base`) and `grain_on` off.
- Reduced motion: no grain. The stage is still, which it already is.

`BoardReflection` draws, mirrored about `origin.y + grid_size.y * cell_size`:
- each operator pill, using `draw_operator()` with its `light_level()` but no aura;
- each Emitter orb;
- each Observer ring, using `observer_light()`.

It draws at alpha 0.22 and fades to 0 over one cell height. It uses `draw_set_transform` with a negative y scale. It is hidden whenever `StageLight.reflection_shown(UiStyle.portrait_form(), high contrast, reduced, room_px, cell_size)` is false. It redraws only while some light is changing or the board changes, so it does no work when everything is still.

- [ ] **Step 1: Write the failing tests**
  - In `test_atmosphere_smoke.gd`, change the check at line 255 ("it is hidden on a level without entropy"). The new check: on a level without entropy, `backdrop.visible and backdrop.stage_shown() and not backdrop.is_active()`. The entropy-level check at line 270 keeps `is_active()`.
  - Add: in high contrast, `stage_shown()` is false and the backdrop still draws flat. Under reduced motion, grain is off (read the `grain_on` uniform).
  - In `test_board_smoke.gd`, check the reflection: on level 1 at 1280x720 it is shown if there is room below the board (it may not be; assert that `shown() == StageLight.reflection_shown(...)` with the real numbers); at 390x664 it is never shown; in high contrast it is never shown; and when shown, it lies wholly below the board's bottom edge and never overlaps the HUD (`Hud.board_area()`).
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement it.** Update both headers and the board's layer list in its header (spec 11.1 names: add `BoardReflection` after `BoardFrame`).
- [ ] **Step 4: Run them and see them pass**, plus `test_hud_layout_smoke.gd` (no layout change) and `test_rotation_smoke.gd`.
- [ ] **Step 5: Commit**: "Dark Stage: the stage on every level and the floor reflection"

---

### Task 9: Board smoke test for light, modes and the budget

**Files:**
- Modify: `tests/ui/test_board_smoke.gd`

**Interfaces:**
- Consumes: everything above. `OperatorView.aura_visible()`, `Particle.trail_copies()`, `ParticleSpawner.effect_count()`, `BoardReflection.shown()` and `EntropyBackdrop.stage_shown()`.
- Produces: `func _visible_light_quads(board) -> int`. This counts the auras that are visible, plus halos (particles with `halo_alpha() > 0.01`), plus trail copies, plus effects with `effect_alpha() > 0`.

Checks (drive the replay with `step()` / `set_process(false)` as the existing smoke tests do):

- [ ] **Step 1: Write the checks**
  1. **Lit on act:** on a level where an Echo duplicates (find one from the level files: the first level whose stored solution has a `"multiplier"` that acts), step the replay until its operate event. That view's `light_level()` rises over the following steps. Its `aura_visible()` is true. An operator that only passed a particle (`KIND_PASS`) stays at 0.
  2. **Modes mid-replay (Review Focus 2):** while an aura shows, switch high contrast on. On the next frame `aura_visible()` is false for every view, `light_level()` is unchanged, the reflection is hidden and `stage_shown()` is false. Repeat with reduced motion.
  3. **Rewind (Review Focus 1):** pulse, step until an aura shows, then rewind. No view's light rises afterwards, and every lit level only falls until it reaches 0.
  4. **Budget (Review Focus 3):** on level 25, at the fastest cascade speed, step the whole replay at 1/60 s. `_visible_light_quads()` never exceeds `operator_count + 2 * particle_count + 12`. That is: one aura per operator, a halo plus core per particle, and a dozen effects.
  5. **Upright:** at 390x664 the reflection is never shown, and every other check above holds.
  6. **No errors:** `_check_no_errors()` after each.
- [ ] **Step 2: Run it**: `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null`. Expected: exit 0. Fix what fails in the task that owns the code, not in the test.
- [ ] **Step 3: Commit**: "Dark Stage: board smoke checks for light, modes and budget"

---

### Task 10: Whole check, documents and screenshots

**Files:**
- Modify: `docs/superpowers/specs/2026-11-17-visual-style-design.md` section 3.1 (the final token values from Task 1), and section 9 (mark Phase 1 as landed)
- Modify: `CLAUDE.md` (the "One style" bullet: Phase 1 of Dark Stage, `StageLight`, `LightTextures`, `BoardReflection`, `LIGHT_EASE_MIN`; the commands list: `test_stage_light`, `test_light_textures`)
- Modify: `project.godot` `application/config/version` (raise the minor version, as each test build does)

- [ ] **Step 1: Run every check**

```sh
$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null                 # exit 0
$GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null              # exit 0
$GODOT --headless --path . --script res://tests/hint_player.gd 2>/dev/null                # exit 0
for t in test_board_smoke test_atmosphere_smoke test_hud_layout_smoke test_full_game test_rewind_smoke test_wave_timing_smoke test_touch_hints_smoke test_rotation_smoke test_hint_smoke test_language_smoke; do
  $GODOT --headless --path . --script res://tests/ui/$t.gd 2>/dev/null; echo "$t $?"
done                                                                                       # every one 0
$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null               # 0 / 0 / 0
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd 2>/dev/null                # exit 0
```

- [ ] **Step 2: Measure the screenshots.** Every run must exit 0, with every region "short by 0":

```sh
for size in 1280x720 960x540 390x664 360x560; do
  $GODOT --headless --path . --script res://screens/shots.gd -- --size $size 2>/dev/null; echo "$size $?"
  $GODOT --headless --path . --script res://screens/shots.gd -- --size $size --lang he 2>/dev/null; echo "$size he $?"
  $GODOT --headless --path . --script res://screens/shots.gd -- --size $size --touch 2>/dev/null; echo "$size touch $?"
done
```

- [ ] **Step 3: Save the board shots to look at.** Run with a display: `$GODOT --path . --script res://screens/shots.gd -- --out /tmp/dark-stage --only board,result_win3 --scales 1.0`. Check that the board shows glass cells, pills, an Observer ring and no plate, in normal and high contrast. Give the PNGs to the owner.
- [ ] **Step 4: Phone check, by a human.** Run `bash deploy/site/scripts/build-site.sh` (export only; deploying is the owner's step). Play level 25's replay on one iPhone and one mid-range Android phone. Record the frame rate in this plan's notes below. If it misses 60 fps, apply spec section 14 in order: drop the trail (`trail_copies` returns 0), then the reflection.
- [ ] **Step 5: Update the documents, then commit**: "Dark Stage Phase 1: documents, version"

## Notes

- Planning marks in `_draw_paths` and the preview still use `danger()` (Task 7). Phase 2 reviews them together with the token change.
- Task 7 left these static `danger()` marks (not effects, so they kept their colour in Phase 1):
  - `src/main/game_board.gd`: the `_draw_paths()` cross where a predicted path ends lost; the preview's ghost outline on a cell where the armed operator cannot go; the drag target tint on a cell that is not free; the `_draw_mistakes()` outlines and badges ("Retry and show my mistakes").
  - `src/ui/tutorial_stage.gd`: the static step picture's refused-collector badge, its "lost" cross and label, an operator's "bad" word label, and the gauge note out of the zone (`_note`, a label).
  - The debug heatmap's yellow-to-red ramp in `game_board.gd` (debug builds only).
  - The end-of-level flash plate still uses `UiStyle.panel_box(&"note")` and shows at once; only its tint eases in.
- Phone check results: pending — owner to run on an iPhone and a mid-range Android
