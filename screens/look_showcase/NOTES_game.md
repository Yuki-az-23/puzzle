# Look showcase: the game-side map (for the builder)

Written 2026-11-20 from the `look-showcase` worktree (off master, 958bed7).
Read-only survey; line numbers are of that commit. "Verified" means I ran it
here (Godot 4.6.2, macOS, Apple M4, "OpenGL API 4.1 Metal - Compatibility");
"not verified" means it is from the engine's documented behaviour only.

## 0. The five things that will bite first

1. **Running the scene starts every autoload** (`project.godot` 19-29), also
   for `$GODOT --path . res://screens/look_showcase/look_showcase.tscn`.
   `SettingsManager` has loaded the player's real `user://settings.cfg`, so
   `ThemePalette.high_contrast()` / `reduced_motion()` / `font_scale()` return
   the PLAYER's values, and every `SettingsManager.set_*()` call saves to the
   player's file (debounced 0.5 s, and at once on window close / focus out:
   `settings_manager.gd` 150-154, 296-309). See section 2 for the safe way to
   do the live toggles.
2. **Music starts by itself** on desktop: `AudioManager._update_music()`
   (`audio_manager.gd` 1087-1094) starts it as soon as its streams are
   rendered, with no Main needed. Call
   `get_node_or_null(^"/root/AudioManager").call(&"set_music_hold", true)` in
   the showcase's `_ready()` (line 462) unless the owner wants the music.
3. **A shader that fails to compile draws the node's plain colour** (a
   ColorRect goes white, verified), with no crash and exit code 0. The error
   is only on stdout/stderr (section 7). Grep every run for `SHADER ERROR`.
4. **The engine translates a Control's `text`** when the player's language is
   not English and the text equals a catalog key ("Settings", "Pulse", ...).
   Showcase texts are English only: set
   `auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED` on the showcase
   root (children inherit). Do not call `I18n.t()`.
5. **Nobody fits the window.** Main does that (`main.gd` 402-425). Without it
   the project's stretch (`canvas_items` / `expand`, base 1280x720) scales a
   960x540 window to 0.75 instead of laying it out at its own size, and
   `UiStyle.portrait_form()` stays false. Section 6 has the four lines.

## 1. What a standalone scene can preload

All of these are plain `const X := preload(...)`; none uses a global autoload
name, so they compile anywhere. "Reads settings" means: looks up
`/root/SettingsManager` at call time through `Engine.get_main_loop()`
(`ui_style.gd` 500-506, `theme_palette.gd` 48-54) and falls back to the
defaults when it is missing. In a scene run it is NOT missing (see 0.1).

| Script | Safe statics (pure) | Reads settings | Needs the tree |
|---|---|---|---|
| `src/ui/stage_light.gd` (94 lines) | everything: `new()`, `hit()`, `step(delta)`, `fade_out()`, `reset()`, `level`, `effect_seconds()`, `envelope(t, duration)`, `observer_fill()`, `reflection_shown(portrait, hc, reduced, room_px, cell_px)`, `breath(t)` | no | no |
| `src/ui/light_textures.gd` (151) | `aura(op_type)`, `halo()`, `additive_material()` (one shared `CanvasItemMaterial`, BLEND_MODE_ADD); `SIZE` 128 | no | no (makes ImageTextures on first call, ~16k `set_pixel` each: call them once in `_ready`, not in the first lit frame) |
| `src/ui/ui_style.gd` (1281) | `color_for(token, hc, mode)` (576), `tokens(hc, mode)`, `font(weight)` (611), `mono_font(weight)` (616), `font_for(step)`, `type_px_at(step, scale)` (767), `content_base_size()` (702), `is_portrait()` (729), `is_compact()` (752), `compact_or()`, `contrast_ratio()`, `box()` (864), all consts | `color(token)` (586), `px()` (681), `text_px()` (687), `type_px()`, `motion()`, `glow_level()`, `glow_color()`, `draw_led()`, `draw_scanlines()`, `focus_box()`, `button_box()`, `panel_box()`, `theme()` / `build_theme()` | no |
| `src/ui/theme_palette.gd` (446) | `draw_text_centered()` (413, uses `font()`), `draw_arrow_head()` (426), `draw_dotted_line()` (437), `contrast_on()` | every colour function (120-238), `font_size()`, `make_button()`, `make_label()`, `style_*` | `connect_changed(cb)` (100) connects to `SettingsManager.setting_changed` |
| `src/operators/operator_view.gd` (329) | `pill_points(rect, dir)` (192), `edge_width(extent, selected)` (216) | `draw_operator(canvas, rect, type, dir, alpha, selected, wireframe, lit)` (231): reads high contrast and tokens | the node itself is a Control you can `new()`; its `_process` drives the light |
| `src/grid/grid_cell.gd` (737) | `glass_rect(cell_size)` (303), `rounded_points(rect, radius)` (311), `emitter_glow_alpha(t)` (297) | `draw_emitter_orb()` (710), `draw_observer_rings()` (724) | the node takes focus and draws text through `I18n` (`_draw_collector` 692): do not instance it, redraw its look |
| `src/particles/particle.gd` | `shape_points(shape, radius, center)` (358), `radius_for()`, `core_radius()`, `glow_alpha()` | `draw_icon(canvas, center, radius, type, state, label, alpha, wireframe, trail_dir, sub_label, density, light)` (392) | no |
| `src/ui/key_hints.gd` (137) | `detect_touch_only()` (70; desktop: `OS.has_feature("mobile")`, web: two `matchMedia` calls), `is_key_press(event)` | no | no. `shared()` is only set up by Main; the showcase calls `detect_touch_only()` itself. `touch_override` is a test switch: leave it alone, keep your own "pretend touch" flag |
| `src/ui/chamfer_stylebox.gd` (242) | `new()` + properties; `outline_points()` | no | no. It is the OLD look (cut corners); the landing page has pills. Use it only for keycaps in the legend, if at all |
| `src/systems/game_types.gd` | `OpType` (43), `ParticleType` (36), `CellKind` (46), `op_color(type, mode)` (485), `op_symbol()` (478), `particle_color(type, mode)` (388), `particle_shape()`, `DIR_*` (210-213), `OP_COLORS` (191), `PARTICLE_COLORS` (165) | no | `op_name()`, `particle_phrase()`, `state_name()` go through Names / I18n: they follow the player's language |
| `src/systems/names.gd` | `operator(t)` "Kin", `sign_of(t)` "+", `signed(t)` "Kin [+]" (173), `particle(t)` "Amplitude", `EMITTER`, `OBSERVER`, `BARRIER`, `EQUILIBRIUM`, `BASIS`, `OVERLORD`, `GAME_TITLE`, `emitter_tag(i)` "E1", `observer_tag(i)` "O1" | no | `particle_phrase()`, `spoken()`, `gauge_ends()` call `I18n.t` (follow the language): avoid |

Not usable: `src/ui/glass_pill_box.gd` does not exist yet (the spec's section
10 plans it for Phase 2). The showcase draws its own pills.

There is **no `.gdshader` file anywhere in the project** today: both existing
shaders are strings inside scripts (`EntropyBackdrop.SHADER_CODE`,
`entropy_backdrop.gd` 80-192; `BoardReflection.SHADER_CODE`,
`board_reflection.gd` 48-65), compiled once into a `static var` Shader and
shared. The showcase's `.gdshader` files will be the first; Godot writes a
`.gdshader.uid` next to each (commit them, like the `.gd.uid` files). Load
them with `preload("res://screens/look_showcase/x.gdshader")` and share ONE
`Shader` per file.

No test scans `screens/`: `test_display_names`, `test_web_value` and
`i18n_catalog` walk `res://src` only, so a showcase script may type "Kin" or
a colour literal without failing a test. Still take the names from `Names`.

## 2. The live toggles without touching the player's settings

The reused statics (`draw_operator`, `draw_icon`, `draw_emitter_orb`,
`UiStyle.color`) read high contrast, reduced motion, colour-blind mode and
font scale from the autoload. Two ways; pick one and say so in the header.

**A. Own flags, own drawing (cleanest).** Keep `_high_contrast`, `_reduced`,
`_graphics` in the showcase and take colours with the pure
`UiStyle.color_for(token, _high_contrast, &"off")`. Then you cannot call
`draw_operator()` / `draw_icon()` for anything the toggle must change (they
would follow the player's file, not the toggle), so the pill is redrawn in
the showcase from `pill_points()` + the numbers in section 3.

**B. Redirect, as `screens/shots.gd` does** (lines 232-243, restore 309-315):
before anything else, `settings.set(&"settings_path",
"user://look_showcase_settings_%d.cfg" % OS.get_process_id())`, then
`settings.call(&"load_from_disk")` (defaults), and from then on
`set_high_contrast()` / `set_reduced_motion()` are safe and every game static
follows the toggle, with `setting_changed` emitted for free. On exit
(`_exit_tree` AND before `quit()`): `flush`, put `settings_path` back,
`load_from_disk`, delete the scratch file. The close-request flush
(`settings_manager.gd` 150-154) then writes the scratch file, never the
player's. Cost: a scratch file under `user://` (shots.gd leaves the same
kind), and the showcase always starts from defaults, not from the player's
settings. `load_from_disk()` also calls `I18n.apply("en")`, which is what the
showcase wants.

Never call a `SettingsManager.set_*()` without B. Never call `SaveManager`
at all. Setting `node.high_contrast_mode = true` directly (no setter) does
not save by itself, but any later save would write it if the player had ever
overridden that key (`_save_settings` 338-366 writes `_overrides` keys with
the live values): do not use that shortcut.

What a windowed run does write, by design of the autoloads: a log under
`user://logs/`. I checked after a windowed probe: `settings.cfg` and
`save.cfg` kept their old modification times.

## 3. How the board is drawn today (to match or to deliberately replace)

### Operator pill (`operator_view.gd`)
- Geometry: capsule, long axis along the facing direction (vertical when the
  direction is zero, as in the tray). `PILL_LENGTH` 0.86 and `PILL_WIDTH`
  0.56 of the cell's shorter side (40-41); `CAP_SEGMENTS` 8 points per half
  circle (47); `pill_points()` 192-210 gives 18 points, not closed.
- Idle fill (258-271): per-vertex colours along the axis, t from -1
  (trailing) to +1 (leading): `surface.glass` (white at 5 %) lerped to the
  operator colour at alpha `IDLE_TINT` 0.35 (43) over t in 0.2..-0.2, so the
  trailing half is tinted. High contrast: the colour x 0.55, opaque (263).
- Lit fill (266-268): `color.lerp(solus, (t + 1) / 2)`, opaque, mixed in by
  `lit` 0..1. The fill stays in every mode.
- Highlight (273-285): one `glass.highlight` (white 16 %) line along the
  upper or left side, inset `max(1, 0.06 x extent)`, width
  `max(1, 0.03 x extent)`, alpha x (1 - 0.5 x lit). None in high contrast.
- Edge (287-294): `color.lightened(0.4)` at alpha 0.7; white when selected or
  in high contrast. Width `edge_width()` 216-219: selected
  `max(3, 7 % of the cell)`, else `clamp(4 %, 1, 2)` px.
- Symbol (296-321): drawn lines, never a font glyph. Arm 0.16 x extent (0.2
  with no direction), stroke `max(min(2.5, 0.15e), 0.075e)`, a shadow stroke
  under it. Ink white; dark (`board.bg`) once `lit > 0.5`. Plus = two lines,
  minus = one, times = three spokes at 60 degrees, divide = one slash
  (-0.6 arm, +arm) to (+0.6 arm, -arm). Moved back 0.11 x extent from the
  centre when there is a chevron.
- Chevron (323-329): white arrow head at 0.4 x extent in front of the centre,
  over a dark one 2 px further.
- Aura (inner class `AuraGlow`, 83-101; set up in `_init` 104-114): a child
  Node2D named "Aura", `show_behind_parent = true`,
  `material = LightTextures.additive_material()`, one
  `draw_texture_rect(LightTextures.aura(op_type), ...)` over a square of
  `AURA_SCALE` 2.4 x the cell (45), centred. Tint and strength are its
  `modulate` = operator colour with alpha = light level (176-177). Visible
  only while `aura_visible()` (154-156): level > 0, not wireframe, not high
  contrast, not reduced motion; its `_draw` checks the two settings again
  (91). **This is the "existing cheap textured glow" for the Light graphics
  mode.**
- Appear (136-139, 161-163): alpha 0 -> 1 over `LIGHT_EASE_MIN`, no scale.

### Cell (`grid_cell.gd`)
- 542: the whole cell rect in `board.bg` first.
- Glass (`_draw_glass` 552-580): a rounded square inset by `GLASS_INSET`
  0.07 of the cell (84), corner radius `GLASS_RADIUS` 0.16 of the cell (85),
  `CORNER_SEGMENTS` 6 (88); fill `surface.glass`; a `glass.highlight`
  gradient over its top `GLASS_HIGHLIGHT` 0.2 (86) fading down to 0; a 1 px
  `board.grid` (`#1a1a3a`) outline. High contrast: opaque `surface.cell`,
  2 px `board.grid` (`#3a3a6a`), no highlight.
- Barrier (`_draw_wall` 617-635): the same shape in solid `surface.wall`
  (`#262b40`), a brick hatch in `color.darkened(0.45)` (2 px lines: two
  horizontal at thirds, one vertical per row at 0.33 / 0.66), a 2 px
  `color.lightened(0.25)` outline. No highlight.
- Emitter: orb (`draw_emitter_orb` 710-716) radius 0.3 x extent, fill in the
  particle colour at alpha 0.22 (0.3 in high contrast), ring at 0.7 (1.0),
  width `max(1.5, 0.03e)`. Over it (`_draw_source` 638-661) the particle icon
  at radius 0.17e, moved back 0.14e, and a white arrow head at 0.4e. Under
  it the breathing halo: child Node2D "Glow" (`CellGlow` 133-146), additive
  `LightTextures.halo()` over `GLOW_SCALE` 1.0 x the cell (101), particle
  colour at alpha `emitter_glow_alpha(t)` = 0.25 + 0.15 x `StageLight.breath(t)`
  (89-90, 297). Not in high contrast / reduced motion.
- Observer (`draw_observer_rings` 724-737): radius 0.42e; a solus wash at
  0.1 x light inside (not in high contrast); the track ring in solus at 0.22
  (`line.control` in high contrast), width `max(2, 0.05e)`; an inner ring at
  0.3e in the accepted particle's colour at 0.55; the fill arc clockwise from
  the top (-PI/2) to `TAU x light` in solus, width `max(3, 0.08e)`. A full
  Observer adds the halo in solus at `OBSERVER_GLOW_ALPHA` 0.5 (92). Text:
  accepted icons at radius 0.085e above, "d/r" below (694-704).
- **Today's refused cue** (`refused()` 263-270, `CellRefused` 164-186): a
  `board.bg` overlay at `REFUSED_SHADE` 0.4 x strength and a small
  `stage.muted` grey cross (arm 0.12e, width `max(2, 0.04e)`), driven by a
  `StageLight` (rise 0.5 s, fall 0.8 s). It is deliberately NOT red: the game
  look spec, section 7 and decision 7, removed red ("A rejected or lost
  particle no longer flashes its cell red"), and its Phase 1 tests check "no
  red in any board effect". **The red edge the showcase shows is a new owner
  request that overrides that ruling**; say so on screen or in the header,
  and note that porting it means changing spec section 7 and that test. Red
  tokens that exist: `status.danger` `#ff7a7a` (text red, 4.5:1) and
  `status.danger.fill` `#dc2626`; the Amplitude particle is `#ef4444`.

### Particle (`particle.gd`)
`draw_icon()` (392) draws shape + pattern + outline + core + optional halo.
Shapes: circle / square / triangle / diamond for Amplitude / Frequency /
Resonance / Decay (`GameTypes.PARTICLE_SHAPES` 160), patterns solid / hatch /
dots / stripes. Core share `CORE_SHARE` 0.22 of the radius (63). Halo and
trail are additive `LightTextures.halo()` quads (`draw_light` 323,
`TRAIL_COPIES` 5).

### Stage (`entropy_backdrop.gd`)
One full-rect ColorRect, one shader, no loops (80-192). The stage term
(127-136, 185-189): `stage_tint` = `board.bg` `#030304`; a violet
(`stage.chaos` `#6619ff`) radial at UV (0.5, 0.38), radius 0.6, peak
`STAGE_VIOLET_ALPHA` 0.18; a floor band in solus under `floor_y` at
`FLOOR_ALPHA` 0.035 fading over one cell; a vignette
`1 - 0.6 * smoothstep(0.45, 1.0, length(UV - 0.5) * 1.4)`; grain
`(hash(FRAGCOORD.xy) - 0.5) * 0.03` (`GRAIN_ALPHA` 0.03) that **never
changes over time**. High contrast: flat `bg.base`, no grain. Reduced
motion: no grain at all (328). The showcase replaces this term with the
landing shader; note the difference to the owner: the page's grain steps 14
times a second, the game's rule today is a static grain, off under reduced
motion (the task keeps it visible but still there; that is a second
deliberate change against spec section 7 "Stage" and section 11).

### Reflection (`board_reflection.gd`)
Not a shader trick: the bottom row's pieces drawn again under
`draw_set_transform(Vector2(0, 2 * mirror_y), 0, Vector2(1, -1))` (185-205),
with a tiny shader that multiplies alpha by `ALPHA` 0.22 (46) and fades it
over one cell using a `varying` distance from the mirror line (48-65). Shown
only when `StageLight.reflection_shown()` (never upright, high contrast,
reduced motion, or with less than half a cell of room under the board).

## 4. Timing constants (exact)

| What | Value | Where |
|---|---|---|
| No light 0 -> full or full -> 0 faster than | `UiStyle.LIGHT_EASE_MIN` = 0.5 s | `ui_style.gd` 387 |
| Operator light rise | `StageLight.RISE_SECONDS` = 0.5 s, linear | `stage_light.gd` 20, 51-58 |
| Operator light fall | `StageLight.FALL_SECONDS` = 0.8 s, linear, starts when full | 21, 59-60 |
| Hit while lit | rises again from the current level, never dips; leftover time in a step that reaches full starts the fall (frame-rate independent) | 47-60 |
| One-shot effect | `envelope(t, duration)`: linear rise 0.5 s, hold, linear fall 0.5 s; total `max(duration, 1.0)` | 65-76 |
| Emitter breath | `BREATH_PERIOD` = 6.0 s, `0.5 - 0.5 cos(TAU t / 6)`, alpha 0.25..0.40 | 22, 93-94; `grid_cell.gd` 89-90 |
| Observer fill | eases at most `1 / LIGHT_EASE_MIN` per second, both ways; jumps under reduced motion | `grid_cell.gd` 430, 443-447 |
| Chrome glow breath | `GLOW_PERIOD` = half a music phrase (4 s per the comment), alpha 0.10..0.22; 0 in high contrast and reduced motion | `ui_style.gd` 392-394, 784-796 |
| Balance rings breath (backdrop) | 6.0 s | `entropy_backdrop.gd` 60 |
| Replay step (for the auto demo's pacing) | `STEP_SECONDS` 0.35 s (spec section 7) | game look spec 185 |
| UI motion | `MOTION_FAST` 0.12, `MOTION_BASE` 0.18, `MOTION_SLOW` 0.32 (layout only, never light) | `ui_style.gd` 388-390 |

Drive every showcase light with a `StageLight` instance per light and
`step(delta)` in `_process`; the red refused edge is one more `StageLight`
(or `envelope()`), so the "no rise under 0.5 s" rule holds by construction.
Under reduced motion: no stepping; show the static edge for a moment and
remove it (the game's own cue keeps easing in every mode, `grid_cell.gd` 46).
A stress multiplier must still light through `hit()`, never set `level = 1`.

## 5. Mode rules to honour (game look spec sections 4, 7, 11)

| | Normal | High contrast | Reduced motion |
|---|---|---|---|
| Stage | tint, floor, vignette, grain | flat `bg.base` `#1a1a1a` | still (the task: grain stays but does not step) |
| Operator lit | fill + aura | fill only | fill only, no aura |
| Emitter | orb + breathing halo | orb, no halo | orb, no halo, no breath |
| Observer | ring fills, halo when full | ring fills, no halo | ring fills at once |
| Particle | core, halo, trail | shape only | no halo, no trail |
| Reflection | where there is room, landscape only | off | off |
| Focus | ring + brighter fill + halo | yellow `#ffe14d` ring, 4 px, no halo | ring, no halo |

Sizes: targets at least 44 px (`UiStyle.SIZE_TARGET` 322), text at least
12 px (`MIN_TEXT_PX` 306), at 1280x720, 960x540 and upright 390x664 /
360x560. The web export's rules for the real port (spec section 4, lines
105-107): no per-pixel light loops, no second viewport, no
`hint_screen_texture`, no post-process pass. **The landing aura shaders have
small fixed loops, so they break "no per-pixel loop" on purpose**: that is
exactly what the showcase's stress readout is for, and why Light mode
exists. Say it in the on-screen legend.

*Superseded 2026-11-24 (spec 15.31, look port design section 10, answer 1):*
the game now uses the landing page's operator colours, moved where a rule
fails: Kin `#ff901f`, Tide `#13c788`, Echo `#5a76fe`, Prism `#f64ca0`
(`GameTypes.OP_COLORS`), with a set of its own for each colour-blind mode
(`op_color(op, mode)`). The aura shaders keep the page's own light colours.
Written before that ruling: operators kept the game's old colours (decision
2: Kin `#f59e0b`, Tide `#06b6d4`, Echo `#ec4899`, Prism `#10b981`) and a
"page colours / game colours" toggle was suggested.

Tokens that already exist for the stage (`ui_style.gd` 93-138, high contrast
141-184): `board.bg` `#030304`, `board.grid` `#1a1a3a`, `surface.glass`
white 5 %, `glass.highlight` white 16 %, `light.solus` `#fff4e0`,
`stage.fill` `#fff4e0`, `stage.chaos` `#6619ff`, `stage.muted` `#8f979c`,
`text.primary` `#eef0ff`, `text.secondary` `#a3abcf`, `focus.ring` white.

Fonts (`ui_style.gd` 267-312, 611-672): `UiStyle.font(weight)` is Space
Grotesk, `UiStyle.mono_font(weight)` JetBrains Mono, weights 400 / 500 /
600 / 700 as cached `FontVariation`s. They work in any scene. The Theme is
only on Main and the window when Main runs, so the showcase sets
`theme = UiStyle.theme()` on its root (or `add_theme_font_override`) or its
Labels and Buttons fall back to the engine font. `TYPE_SCALE` (287-301):
caption 14, body 16, label 18, heading 22, title 32, display 52, numeric 16
mono, section 12 mono bold.

## 6. Running, window size, options, the PNG

- A scene path as the last engine argument runs that scene with autoloads:
  `$GODOT --path . res://screens/look_showcase/look_showcase.tscn -- --stress 24 --seconds 8 --quit`.
  Everything after `--` is in `OS.get_cmdline_user_args()` (verified:
  `["--stress", "24"]`); shots.gd parses the same way (`_parse_args`, 210).
  Quit with `get_tree().quit(code)`.
- Window size: the engine flag `--resolution 960x540` before the scene path,
  or `get_window().size = Vector2i(...)` (shots.gd sets `root.size`, 262).
  Then fit it as Main does (`main.gd` 402-425), in `_ready` and on
  `get_window().size_changed`:
  `var scale := DisplayServer.screen_get_scale(window.current_screen)`;
  `var points := Vector2(window.size) / maxf(1.0, scale)`;
  `var portrait := UiStyle.is_portrait(points, _portrait)`;
  `window.content_scale_size = UiStyle.content_base_size(Vector2(window.size), scale, UiStyle.FORM_UPRIGHT if portrait else UiStyle.FORM_LANDSCAPE)`.
  Keep `_portrait` in the showcase; do not call `UiStyle.set_form()`
  (a static the game owns) unless you put it back to `UiStyle.FORM_LANDSCAPE` on exit.
  `UiStyle.is_compact(size)` is true below 1280x720.
- PNG (shots.gd 573-577): `await RenderingServer.frame_post_draw`, then
  `get_viewport().get_texture().get_image().save_png(path)`. Verified in a
  windowed run: the image is 1280x720 and holds the shader output. It needs
  a real display: `DisplayServer.get_name() == "headless"` (shots.gd 214)
  means no picture, so `--shot` under `--headless` should print that and
  exit non-zero. For `--shot`, wait at least 0.5 s + a few frames after the
  sample pulse so an aura is at full, and let `--shot` take a time (a still
  under reduced motion is the safest default picture).
- Renderer name for the readout (verified values):
  `RenderingServer.get_current_rendering_method()` -> `gl_compatibility`,
  `get_current_rendering_driver_name()` -> `opengl3`,
  `get_video_adapter_name()` -> `Apple M4`,
  `get_video_adapter_api_version()` -> `4.1 Metal - 91.7`.
- **Frame numbers**: `Engine.get_frames_per_second()` is updated once a
  second (it read 1.0 after 20 frames, verified): keep a ring of `_process`
  deltas for the last 2 s and report count / sum, mean and max yourself.
  With vsync on, every frame time is the display's interval however cheap the
  shaders are, so the stress numbers only show a cost once it exceeds a
  frame. For the unattended run switch it off:
  `DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)` (and
  say "vsync off" in the printed line; restore is not needed, the process
  quits). `RenderingServer.get_rendering_info(RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)`
  works here (4 for 4 rects) and is worth printing next to the frame time:
  it shows broken batching directly. GPU time through
  `viewport_set_measure_render_time()` is not verified in Compatibility.
- Input: the game's actions are put into the InputMap by the `GameEvents`
  autoload at startup and follow the player's bindings. The showcase reads
  plain keys in `_unhandled_key_input` (or uses only the built-in `ui_*`
  actions) and does not add or change InputMap actions.
- Other workflows run Godot in sibling worktrees: `pgrep -fl Godot.app`
  and WAIT before each run (I missed that once; nothing broke, but two
  windowed runs would steal each other's focus and skew frame times).

## 7. Shader traps (Godot 4.6.2, GL Compatibility, canvas_item)

**Errors and how to read them (verified).** `Shader.code = ...` (or loading
a `.gdshader`) runs Godot's own shader-language compiler at once, in a
windowed run AND under `--headless` (the dummy renderer parses too). A
mistake prints, on stdout/stderr:

    --Main Shader--
        3 | void fragment() {
    E   4->  COLOR = vec4(undefined_thing, 1.0);
    SHADER ERROR: Unknown identifier in expression: 'undefined_thing'.
              at: (null) (:4)
    ERROR: Shader compilation failed.
       at: set_code (drivers/gles3/storage/material_storage.cpp:2649)

(headless: `servers/rendering/dummy/storage/material_storage.cpp:190`). So
`$GODOT --headless --path . res://screens/look_showcase/look_showcase.tscn -- --seconds 1 --quit 2>&1 | grep -B8 "SHADER ERROR"`
is a fast syntax check. What headless can NOT show is the second stage: the
generated GLSL is compiled by the GPU driver only when the material is first
DRAWN in a windowed run, and a driver error (a too-long loop on WebGL, a
precision or `const` rule) appears only then, as an `ERROR:` block with the
GLSL listing. So: headless for syntax, one short windowed run with every
aura lit (`--stress 4 --seconds 3 --quit`) for the driver, and the web
export for WebGL2 (ANGLE is the strictest; not verified here). A shader that
failed draws the node's untextured colour (white for a default ColorRect),
which on an additive quad is a white square: make the fallback
`color = Color(0, 0, 0, 0)` / `modulate.a = 0` until the shader is known
good, so a failure can never flash. `Shader.get_shader_uniform_list()`
returning 0 entries is a cheap runtime sign of a failed compile for a shader
that has plain uniforms.

**Additive blending.** `LightTextures.additive_material()` is a
`CanvasItemMaterial` with `BLEND_MODE_ADD`; a node has ONE material, so a
node with a ShaderMaterial cannot also use it. Put `render_mode blend_add,
unshaded;` in each aura shader instead. With `blend_add` the result is
`dst + src.rgb * src.a`: write the light into `COLOR.rgb` and its strength
into `COLOR.a` (or premultiply and use `blend_premul_alpha`), and make every
aura reach exactly 0 before the quad's edge (the textures do this with
`_edge()`, `light_textures.gd` 89-91: fade from radius 0.70 to 0.94) or the
quad shows as a faint square on the stage. Additive light over a lit pill
washes out its symbol: the game draws the aura BEHIND the pill
(`show_behind_parent`), keep that. Additive quads stack: 48 auras on one
spot saturate to white, so the stress control should spread them over the
board, not pile them (a white-out is also a brightness jump: safety).

**`modulate` and `COLOR`.** In a canvas_item fragment `COLOR` starts as the
vertex colour x texture, and in Godot 4 the node's `modulate` is multiplied
in after `fragment()`, so a shader that assigns `COLOR = vec4(...)` should
still follow `modulate` (not verified in my probe: check it in the first
windowed run by setting `modulate.a = 0.5` on one aura). If it holds,
driving the aura's level through `modulate.a` needs **no uniform at all**,
and that is what keeps batching (below). The colour given to a `draw_*`
call is the vertex colour and is what `COLOR` holds on entry.

**Per-instance values and batching.** Three ways to give each aura its own
level, tint and phase:
1. One `ShaderMaterial` per aura with `set_shader_parameter()`: simple, but
   every different material is its own draw call; 48 auras = 48 draws. Fine
   on desktop, measurable on a phone.
2. `instance uniform float level;` + `set_instance_shader_parameter()`:
   **works in GL Compatibility in 4.6.2 (verified: a ColorRect with an
   instance uniform set to 0.5 rendered 0.502)**. One shared material; the
   renderer still splits batches per instance value. Instance uniforms
   cannot be samplers, and there is a per-shader limit on them. They do not
   appear in `get_shader_uniform_list()`.
3. One shared material, no uniforms per aura: level in `modulate.a`, tint in
   `modulate.rgb`, and the operator kind chosen by using FOUR shaders (one
   per aura, as the task asks) rather than a `uniform int kind` branch. Items
   that share a material and texture batch into one draw. A per-aura time
   offset can ride in the vertex colour's spare channel only if the tint is
   a uniform; simplest is to accept that auras of one kind move in phase.
Recommended for the showcase: (3) for Full, and print the draw-call count so
the owner sees the difference; if a per-aura phase is wanted use (2).

**`TIME`.** It is a global that never stops and wraps at the project's
rollover (3600 s by default), and it cannot be paused per node, so "reduced
motion freezes all of it" cannot be done with `TIME`. Use a `uniform float
u_time` that the script advances (and stops), as `EntropyBackdrop` does with
`flow` / `breath` (`entropy_backdrop.gd` 340-359: one float uniform per
frame, nothing under reduced motion). Wrap it (`fmod`) so `sin(u_time * k)`
keeps precision on phones (mediump float). The page's 14-steps-a-second
grain is `floor(u_time * 14.0)` fed into the hash: under reduced motion feed
a constant. A global shader uniform (`RenderingServer.global_shader_parameter_*`)
would need a `project.godot` entry: not allowed in this stage.

**Loops.** Godot's shading language accepts `for` loops; GLSL ES 3.0
(WebGL2, the web export) wants loop bounds that are compile-time constants
and unrolls nothing for you. The landing shaders' loops are small and fixed
(in `docs/landing/index.html`: 3x3 at 739-740, 2 at 807, 844 and 952, 3 x 2
at 876-883, 4 at 959): port them with literal bounds (`for (int i = 0; i <
4; i++)`), no `break` driven by a uniform, no loop count in a uniform. A
6-pass loop with `TIME` compiled and drew here (verified). The cost is
pixels x passes: an aura quad at `AURA_SCALE` 2.4 on a 96 px cell is about
230 x 230 = 53k pixels, so 48 auras x a 6-pass loop is about 15M loop
bodies per frame at 1280x720, before overdraw. That is the number the stress
readout exists to show. Keep the quad as small as the aura's falloff allows.

**`hint_screen_texture`.** Reading the screen makes the renderer copy the
back buffer before the item draws (one full-screen copy per item that uses
it unless they share a `BackBufferCopy`), and breaks batching; in
Compatibility on phones it is the most expensive thing on this list, and
the game look spec forbids it (section 4, line 107; the Phase 1 tests check
for it). The page's reflection and "glass" must be ported WITHOUT it: the
floor reflection as closed-form maths in the stage shader (mirror the light
positions passed as uniforms) or as the game does it (draw the pieces again,
flipped: `board_reflection.gd` 185-205). No `SubViewport` either.

**Uniform arrays for light positions.** If the stage shader takes the lit
operators' positions for its floor reflection, use a fixed-size array
(`uniform vec4 lights[8]`) and a fixed loop over it with a level of 0 for
unused slots; the cost is the whole screen x 8, which is the "approach 1"
the spec rejected (section 5) for phones. Light mode must not do it.

**`FRAGCOORD` vs `UV`.** `FRAGCOORD.xy` is in physical pixels (Retina: 2x
the logical size; `content_scale` also changes it), so grain hashed on it is
finer on a HiDPI screen, as on the page. `UV` on a ColorRect is 0..1 with no
aspect: pass `rect_size` as a uniform (the backdrop does, 94, 231-233) and
update it on `NOTIFICATION_RESIZED`. `SCREEN_PIXEL_SIZE` is available
without a screen read.

**Precision.** WebGL on phones may run fragment floats at mediump for
hashes: the classic `fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453)`
bands or freezes there. The backdrop's hash (`entropy_backdrop.gd` 104-108,
`fract`-based, no `sin`) is the safer pattern; if the page's hash uses
`sin`, keep it for "same maths" on desktop but note it for the port.

**The film grain texture.** The page's `.grain` layer is an SVG
`feTurbulence` tile of 220 x 220 (`docs/landing/index.html` 78-80: two
fractal-noise layers, base frequency 0.85 and 0.8, 2 octaves, one light and
one dark through a colour matrix). Remake it on the CPU like
`LightTextures._make()` (`Image.create`, `set_pixel`, once, cached in a
static), 220 px or 256 px, and draw it tiled on a `TextureRect` with
`stretch_mode = STRETCH_TILE` and `texture_repeat = TEXTURE_REPEAT_ENABLED`
(or a ColorRect whose shader samples it with `repeat_enable`), `mouse_filter
= IGNORE`, above everything. `FastNoiseLite` + `NoiseTexture2D` generate on
a thread and are empty on the first frames (and on the single-threaded web
build): making the Image yourself is deterministic. It never moves; it is
the same in Light mode; it is off in high contrast.

**First-use hitch.** A canvas shader is compiled by the driver the first
time it is drawn, which stalls that frame (tens of ms on a phone). If an
aura's first draw is the frame the owner presses the key, the "worst frame
time" readout shows the compile, not the shader. An invisible item is not
drawn, so hiding does not warm it up: keep each of the four auras
`visible = true` at level 0.0 for the first few frames, then start the 2 s
window; in the unattended run, leave the first second out of the numbers.

**Draw order of a ColorRect stage.** The stage is the first child and
opaque (`COLOR = vec4(col, 1.0)`); everything else draws over it in tree
order. `z_index` breaks batching less than a material change but still
splits; prefer tree order.

## 8. Safety checklist for the build (comes first)

- Every light goes through `StageLight` / `envelope()`: 0.5 s up, 0.8 s (or
  0.5 s) down, linear, no overshoot. Stress lights too.
- The grain's amplitude stays at the page's value; the game's own is 0.03 of
  full scale. Stepping grain at 14 Hz is above the 3-per-second flash
  threshold in rate, so it is only acceptable because its amplitude is a few
  percent and its area effect averages out: keep it out of reduced motion
  (still) and high contrast (none), and never raise it for effect.
- The red refused cue: an edge on the cell's rounded square
  (`GridCell.glass_rect()` + `rounded_points()` give the exact shape) plus a
  soft glow, eased by a `StageLight`; no fill flash, no shake, no screen
  tint; a cross or the edge shape makes it "not a particle". Reduced motion:
  the edge at full for about 1.3 s (the eased cue's total), then gone.
- High contrast: no additive quad, no aura shader, no grain, no reflection,
  no glow; flat `bg.base`. Reduced motion: `u_time` stops, no aura, no
  breath, grain still.
- A failed shader must not show as a white quad (section 7).
- Nothing writes `user://settings.cfg` or `user://save.cfg` (section 2).
