# The landing page's look in the game: port design

Date: 2026-11-20. Status: approved by the owner 2026-11-24 (answers and calls in
section 10). The implementation plan is
`docs/superpowers/plans/2026-11-24-look-port.md`.

## 1. Intent

The owner's words: the game should use the SAME look as the landing page
(`docs/landing/index.html`): its real shaders, its grain and its visual
language. No imitation.

Before any game component is touched there is a showcase: one Godot scene that
shows how the look appears and behaves inside the engine.

    GODOT=/Applications/Godot.app/Contents/MacOS/Godot
    $GODOT --path . res://screens/look_showcase/look_showcase.tscn

Everything is under `screens/look_showcase/` (not in the web export). No file
under `src/`, `tests/`, `locale/` or `project.godot` was changed. Screenshots
are in `screens/look_showcase/shots/` and are committed. That folder has a
`.gdignore`, so the editor never imports them (no `.import` files, no
`.godot/imported` copies); they are plain PNGs to open from Finder. The baked
film grain tiles in `screens/look_showcase/grain/` have one too (section 3).

## 2. What the showcase proves

1. **The page's shaders run in Godot unchanged.** The four aura functions
   (`aura_kin / tide / echo / prism.gdshaderinc`) are cut from the page line
   for line (index.html 786-942); Godot's shading language accepted them as
   they are. The stage (`stage_main.gdshaderinc`) is the page's `main()`
   (944-1008) with three kinds of change only: Godot's names and y direction,
   a longer pill list, and the switches listed at the top of that file.
2. **One aura per quad gives the page's picture.** The page sums all light in
   one full-window pass. The showcase draws each aura on its own additive quad
   behind its pill and adds exactly the difference the aura makes after the
   page's tone curve (`aura_quad.gdshaderinc` explains the sum). The "1-pass"
   toggle draws the page's single pass instead, to compare: over the board the
   two pictures differ by 0.9 of 255 on average; the visible differences are
   the cell glass being under or over the aura.
3. **The grain is the page's.** The shader grain is the page's formula and
   steps 14 times a second. The fixed film grain is remade on the CPU from the
   SVG specification's own noise (`film_grain.gd`), baked once for 1x, 2x
   and 3x displays (section 3). Measured on a dark patch,
   1 pixel per point: the page (Chrome) mean 15.7, deviation 14.1 of 255; the
   showcase mean 18.9, deviation 14.0 (its patch also has the faint tint of
   four lit operators).
4. **The page's language makes a HUD and a menu.** Round pills, 1 px lines,
   mono uppercase labels, the gauge, the bright call-to-action, a switch in
   the slider's language, the white focus ring, with the game's bundled fonts.
5. **It runs in GL Compatibility** (the web export's renderer) with no screen
   texture, no second viewport and no post-process pass.

## 3. Shader files, and why they are split this way

- One `.gdshader` per aura (`aura_kin.gdshader` ...), not one shader with a
  mode uniform. Reasons: no branch per pixel; each compiles only its own loops
  (Echo's six ghost pills cost the others nothing); quads of one operator
  share a material; the Light level never loads them.
- Each is four lines: it includes `landing_lib.gdshaderinc` (the page's
  helpers), its aura function and `aura_quad.gdshaderinc` (the quad). Includes
  are relative, so the folder can move into `src/` as it is.
- `stage.gdshader` (the plan) and `stage_exact.gdshader` (the page's single
  pass, the reference) share `stage_main.gdshaderinc`.
- `glass_pill.gdshader` is the page's CSS pill (201-244) as a fragment. On the
  page the pill is HTML, not a shader. Its gradients are the CSS ones, and so
  are its inset shadows: each is the CSS shadow of the "hole" (the pill moved
  by the offset and shrunk by the spread, blurred by a Gaussian of sigma =
  blur / 2, `css_lib.gdshaderinc`). The two wide shades of the lit pill keep
  the page pill's proportion (186 px wide at a 1280 px page), so they scale
  with the pill. The board drives the pill's CSS transitions as the page does:
  fill 0.85 s `ease`, scale 1.02 over 0.8 s `cubic-bezier(.2,.7,.2,1)`, sign
  colour 0.8 s `ease`, each turned back midway in the matching share of its
  time (`SampleBoard.CssTransition`). The tray's small pills follow the same
  values.
- `aura_quad.gdshaderinc` also takes the page's calm backings (`u_calm`,
  index.html 950-957 and 1327-1328): up to two ellipses round reading text
  near the board, where a lit aura dims to 5 %. The showcase feeds the "Sample
  board" heading (6 px round it) and the HUD's wave line (10 px), or upright
  the Pulse row, to the quads and the stage alike.
- `film_overlay.gdshader`: the page's CSS vignette and film grain in one quad.
  Its tile (`film_grain.gd`) costs 0.3 s to make at 1x and about nine times
  that at 3x, too long for a frame, so the 1x, 2x and 3x tiles are baked into
  `grain/` (PNGs plus `stats.json`, 2 MB together, made by `bake_grain.gd`,
  which checks each file against a tile made again: they match texel for
  texel). The folder has a `.gdignore`: an import would fix the alpha border
  and change the premultiplied values. Any other display scale gets its tile
  on a worker thread, and the grain eases out and in again round the change.
- `gauge_band.gdshader`: the gauge's middle band, one capsule with the page's
  three-stop gradient (guilt, solus, grief), drawn between the band's CSS glow
  and the mark, as the page paints them.
- `title_gradient.gdshader`: the title's gradient runs over the page's h1 box
  (line-height .95em + padding .14em = 1.09em, the baseline .821em under its
  top), placed from the font's ascent, not over the Label's taller line.
- `css_glow`, `cta_fill` and `chrome_thumb` take `u_glow`, the gate that
  eases the samples' glows out before high contrast (section 8).

## 4. Port plan, per component

| Component | Today | Port |
|---|---|---|
| Operators on the board (`operator_view.gd`) | glass pill drawn as a polygon, aura = one additive texture | pill = `glass_pill.gdshader`; aura = the operator's aura shader on a quad behind it, level from the same `StageLight`. The texture aura stays as the Light level. |
| Stage backdrop (`entropy_backdrop.gd`) | one shader: tint, violet radial, floor band, vignette, still grain, entropy patterns | the stage term becomes `stage_main`; the entropy patterns stay as they are. The floor reflection moves into the stage shader (the page's pill-only soft reflection) and `board_reflection.gd` goes (call, section 10). |
| Grain | still, 0.03, off under reduced motion | the page's two grains: the stepping shader grain in the stage (Full) and the fixed film layer over the board. Under reduced motion both stay visible, still (answer 4). |
| Operator colours (`GameTypes.OP_COLORS`) | `#f59e0b / #06b6d4 / #ec4899 / #10b981` | the aura shaders' colours everywhere (board, tray, tutorial, HUD, result screen), moved to the nearest passing value where a hard rule fails (answer 1, section 10). |
| Pulse | particles step cell to cell; light rises after arrival | the showcase's forward wave at 6 cells/s to the board edge, each operator's light peaking on the particle's arrival, in sync with the replay; particles carry light cores and trails. |
| Emitters, Observers, Barriers, cells | Dark Stage Phase 1 | the sample board's language (glass cells, hatched Barrier, orb Emitter, Observer track and ring); the Waiting Observers marks stay, at least as large and readable. |
| HUD | Synth Console (chamfered boxes) | the page's language: pills, lines, mono labels, the gauge of the page. Phase 2 of the look spec, with these widgets as the model. |
| Menus | Synth Console | the same language. Phase 3. |

Order: board operators and stage first (one phase, behind the Graphics
setting), then the HUD, then the menus.

Rotated operators (answer 4): the aura quad turns with the pill, and the floor
fade uses the pill's real extent above the floor (the lowest point of the
turned pill), not the upright height. *Built (T4, T4 review):* the shader
measures each pixel's depth along the world's down seen from the turned quad
(`down_dir`), with `floor_dep` the distance from the pill's centre to the
floor in pill units, so the fade line is the board's floor itself in every
facing and the turned pill (long half standing, half width lying) stands
above it; `test_aura_turns_with_pill` checks the depth along the floor in all
four facings. Aura quads reach about 1.3 cells past the
pill, so auras of neighbours overlap and add: the page never lights two at
once. The wave's own overlap uses the showcase's soft cap (1.2); the auras are
additive quads and their sum is bounded by the light budget test of the board
smoke.

The pill on a board cell shows its sign only (call, section 10), plus the
direction chevron the game already draws: facing is a rule of the game, so it
cannot go.

## 5. The Graphics setting: Full / Light

- Where: Settings, the Motion & time tab, the row after Reduced motion; one row
  of two choices, stored in `settings.cfg` (section `accessibility`, key
  `graphics`). Every text in all seven languages.
- **Full** is the default on every device (answer 2): aura shaders, stepping
  grain, floor reflection, tint wash, the wave shader.
- **Light**: no aura shaders: the existing textured glow instead. The grain
  does not step (the film layer stays). No reflection, no tint wash; the wave
  is drawn as the showcase's vertex bands. The stage shader then does no work
  per operator.
- **Slow frames.** At Full, the game watches the frame time (the only measure a
  browser gives reliably; it cannot report the GPU or memory). When the median
  frame time over about 3 s is clearly over budget (over 25 ms, so under 40
  frames a second, the page's own threshold), and not during a load, a screen
  change, a flip, a language change or while the window is hidden or out of
  focus, it switches to Light, once. It says so in the status line and to
  screen readers ("Graphics set to Light: the game was running slowly. You can
  change this in Settings."). The player can switch back in Settings. It never
  switches back by itself, and once the player has chosen Full in that launch
  it never switches again in that launch. The stored setting is what the
  player sees in Settings.
- **Where it counts** (call, after the T2 review): only while the board is on
  screen, the one screen that draws the look and has a status line to say the
  switch on, and only while the effective level (section 8) is Full: in high
  contrast or under reduced motion none of the Full shaders are drawn, so slow
  frames there would change nothing on screen and use up the launch's switch.
- Reduced motion and high contrast win over the level (section 8).

## 6. Change to the look spec: loops in shaders

The game look spec says no per-pixel loop in any shader. Proposed wording:
"No per-pixel loop in any shader, except the four aura shaders, whose loops
are small and fixed (Kin 2, Tide 2, Echo 3 x 2, Prism none), run only at the
Full graphics level, only on the aura's own quad, and only while that operator
is lit." The stage shader loops over at most 8 pills with an early out, as the
page loops over 4.

## 7. The red refused-move signal

The owner asked for red back. Today's cue is a grey cross (the look spec,
section 7, removed red; its tests check "no red in any board effect"). The
port changes that section and that test.

- Shape: a red edge on the refused cell's own rounded square, plus a soft glow
  round it. An edge, never a dot: the Amplitude particle is red too.
- Colour: `#ff4d6a`, a rose red, apart from Kin's orange light and from
  Amplitude's `#ef4444`.
- Safety limits: its level is a `StageLight` (0.5 s up, 0.8 s down), so it
  cannot reach full in under 0.5 s; no shake; nothing outside the cell's
  neighbourhood changes; the glow is at most 40 % of an additive halo.
- Reduced motion: a still red edge for 1.3 s, no glow. It appears at once: it
  is a 3 px line on one cell, not a light.
- It replaces the grey cross of `CellRefused` (answer 3). The grey cross that
  marks a lost particle stays grey: it marks the particle, not a refused move.
  The look spec's no-red rule and its test change for this one signal only.
- Colour rules: `#ff4d6a` is a new token, `board.refused`, with an edge
  contrast pair (3:1 on `board.bg`). It is not a chrome accent: it is only
  about ΔE 16.6 from Amplitude (9.9 under tritanopia), so its shape (an edge
  on a cell, never a dot or a fill) carries its meaning.
- High contrast: a wider edge with a white line inside, no glow.

## 8. Reduced motion and high contrast

| | Full | Light | Reduced motion | High contrast |
|---|---|---|---|---|
| Aura | shader, turns with the pill | texture, turns with the pill | none | none |
| Lit pill fill | yes | yes | yes | flat colour, white edge |
| Shader grain | steps 14 / s | still | still | none |
| Film grain, vignette | yes | yes | yes | none (eased out over 0.8 s) |
| Samples' CSS glows (buttons, gauge, switch) | yes | yes | yes | none (eased out over 0.8 s) |
| Auto demo | yes | yes | off | yes |
| Floor reflection | yes (landscape) | no | no | no |
| Emitter breath, halos | yes | yes | no | no |
| Stage | page shader | page shader, no operators | page shader, time held where it was | flat `bg.base` |

Reduced motion in the showcase is stricter than the page (which keeps a still
aura), and nothing starts moving by itself under it: the auto demo is off (a
pulse by hand still plays, its lights in steps).

Turning high contrast on or off never cuts a light in one frame. The board's
lights already ease through its gates. The samples (HUD and menu) are rebuilt
in the other style, so their glows, the film grain and the vignette share one
gate: going to high contrast it falls over 0.8 s and only then are the samples
rebuilt; leaving it, the samples are rebuilt with the gate at 0 and it rises
over 0.5 s. Two rebuilds are at least 1.3 s apart, so pressing C again and
again cannot make the samples alternate. The violet glow (V) has its own
level at the same rates. Two things differ from today's look spec, and the
owner approved both on 2026-11-24 (answer 4): the grain stays visible under
reduced motion, still, and the grain steps at Full.

Safety: the stepping grain is the only fast element. Its size is the page's:
0.026 of full scale on black, at most 0.071 on white, per pixel, mean zero. It
is never raised. Every light is eased over 0.5 s or more. The page's constant
full-screen tint of a lit operator is divided by the number lit, so several
operators cannot make a full-screen change.

## 9. Measured numbers

Machine: Apple M4 (built-in 120 Hz display), Godot 4.6.2, GL Compatibility
("OpenGL API 4.1 Metal"), 1280x720 window pixels, vsync off, 8 s after a 1.5 s
warm-up. Stress = that many extra auras lit over the board.

Run 2 (2026-11-21, editor closed, the code before the review fixes):

| Level | Auras lit | Frames / s | Mean frame | Worst frame | Draw calls |
|---|---|---|---|---|---|
| Full | 0 | 135.0 | 7.41 ms | 10.5 ms | 269 |
| Full | 4 | 106.8 | 9.36 ms | 14.9 ms | 273 |
| Full | 12 | 112.1 | 8.92 ms | 12.0 ms | 281 |
| Full | 24 | 105.6 | 9.47 ms | 13.1 ms | 293 |
| Full | 48 | 105.4 | 9.48 ms | 13.6 ms | 317 |
| Light | 48 (textures) | 112.4 | 8.90 ms | 12.2 ms | 317 |

A second series (same settings) gave 110, 154, 110, 127, 108 fps for 0, 4,
12, 24, 48 auras and 139 fps for Light 48; another project's test run was
active during two of its runs.

**Reading: these numbers do not measure the shaders.** From 0 to 48 lit auras
the frame time does not rise; the frame rate sits near the display's 120 Hz.
This run was paced by the window system (vsync off in Godot does not stop the
macOS compositor from pacing a window that is not in front), so the shader cost
is hidden below one 8 ms frame. Run 1 (2026-11-20, with the Godot editor open
beside it) was not paced and gave 290-376 fps at 1280x720 for 0-48 auras, and
114 fps at 2560x1440 with 48 auras against 271 with none: about 0.1 ms per lit
aura at that size. What is safe to say: on this desktop 48 lit aura shaders
fit in a frame at 1280x720 with room to spare. **The web export and a real
phone have not been measured**, and they are what decides Light versus Full.
The showcase prints the same line anywhere it runs:

    $GODOT --path . res://screens/look_showcase/look_showcase.tscn -- --stress 24 --seconds 8 --quit

Run 3 (2026-11-21, after the review fixes; another session's Godot runs were
waited out before each run; 5 s each). Since the frame interval is paced, the
readout and the line now carry three more figures:

- **render CPU**: the engine's own CPU time for the frame
  (`viewport_get_measured_render_time_cpu` + frame setup).
- **render GPU**: `viewport_get_measured_render_time_gpu`. It reads 0 in GL
  Compatibility on this Mac (no timer queries), so it says "n/a"; it will on
  WebGL too. It may give a number on another driver.
- **forced frame**: at the end of a `--seconds` run, 30 frames drawn with
  `RenderingServer.force_draw()`, each read back to the CPU, so the GPU must
  finish each before the next. Not paced by the window system; it includes one
  read-back of the window per frame, the same at every stress count.

| Level | Auras lit | Interval mean | Render CPU | Forced frame | Draw calls |
|---|---|---|---|---|---|
| Full | 0 | 7.72 ms | 0.89 ms | 3.9-5.8 ms | 298 |
| Full | 4 (lit) | 9.51 ms | 0.75 ms | 6.2 ms | 302 |
| Full | 24 | 8.86 ms | 0.94 ms | 6.6 ms | 322 |
| Full | 48 | 8.50-10.15 ms | 0.79-1.10 ms | 4.6-8.5 ms | 346 |
| Full, 1-pass | 24 | 8.96 ms | 0.82 ms | 7.7 ms | 322 |
| Light | 48 (textures) | 9.05 ms | 0.89 ms | 4.9 ms | 346 |

Reading: the CPU side does not grow with the auras (under 1.1 ms at 48). The
forced frames rise from about 4-6 ms with none to about 8.5 ms with 48 in two
of three runs, so 48 aura quads cost a few milliseconds of GPU time at
1280x720 on this machine; the spread between repeated runs is as large as
that, so this is an order of magnitude, not a figure to plan with. The
1-pass stage counts its auras on its own ("N in the stage pass" in the
readout, `stage_auras=` in the line): with the four operators lit it is 4.

Run 4 (2026-11-21, final check of the branch as committed; no other Godot
run and no editor open; 8 s each after the warm-up; the showcase turns vsync
off itself for a `--seconds` run). "Interval" is the paced frame interval,
"forced" the mean of the 30 forced, read-back frames.

| Level | Auras lit | Frames / s | Interval mean | Interval worst | Render CPU | Forced frame | Draw calls |
|---|---|---|---|---|---|---|---|
| Full | 0 | 107.0 | 9.35 ms | 13.2 ms | 0.76 ms | 5.6 ms | 298 |
| Full | 4 | 106.8 | 9.37 ms | 12.5 ms | 0.83 ms | 5.9 ms | 302 |
| Full | 12 | 108.0 | 9.26 ms | 12.4 ms | 0.69 ms | 6.3 ms | 310 |
| Full | 24 | 107.3 | 9.32 ms | 12.0 ms | 0.71 ms | 5.3 ms | 322 |
| Full | 48 | 105.2 | 9.50 ms | 13.6 ms | 0.89 ms | 7.5 ms | 346 |
| Light | 48 (textures) | 125.7 | 7.96 ms | 16.0 ms | 1.20 ms | 5.3 ms | 346 |

Again with the engine's `--disable-vsync` as well: Full 0 = 111.6 fps,
forced 4.1 ms; Full 48 = 118.4 fps, forced 8.1 ms; Light 48 = 108.4 fps,
forced 4.6 ms. The frame rate is still paced near the 120 Hz display by the
window system with vsync off in both places, so the frame rate cannot show the
shaders' cost. The forced frames can: 48 lit auras add about 2-4 ms of GPU time
per 1280x720 frame on the M4 (forced 7.5-8.1 ms against 4.1-5.6 ms with none
or with Light), and 4-24 auras are within the run-to-run spread. Renderer
string: `gl_compatibility`, driver `opengl3`, adapter "Apple M4", API
"4.1 Metal - 91.7".

Web, first look (same day): the "Showcase Web" preset (custom feature
`showcase`, `application/run/main_scene.showcase`) exports the showcase alone
to `build/showcase/`. In headless Chrome on the same Mac (WebGL 2,
"WebKit WebGL", single-threaded build) every shader compiled, the readout
showed 60 fps (paced by the browser), 16.7 ms mean, 18.0 ms worst, render CPU
0.77 ms, at 1280x633 with the four operators' auras lighting in turn. With a
390x664 phone emulated (touch, coarse pointer) Auto chose Light. The baked
grain tiles are NOT in that export (their folder has a .gdignore, which the
exporter skips), so the page makes the tile itself on start; in a
single-threaded web build that runs on the main thread. A real phone is still
not measured.

Run notes. A `--shot` waits for a drawn frame. On this Mac a window that the
system stops drawing (a covered window, with no error) used to hang, then gave
up after 10 s with exit code 4. It now draws the frame by force after 1.5 s
(as the forced-frame burst does) and saves that, and says so in its line
("forced draw"); exit code 4 is left for a forced draw that also fails. In run
3, 15 of 16 shots took the forced path; the pictures are the same.

Run 5 (2026-11-21, final check of the showcase-wave branch: the real pulse
and the forward waves; 1280x720, `--scale 1`, 8 s after the warm-up, one run
at a time; the Godot editor of the main checkout was open, which as in run 1
left the window unpaced). Pulses ran the whole time (`--keys` with P every
0.3 s, so a new pulse starts as soon as one ends); "fronts" is how many were
live at the end of the run.

| Level | Auras lit | Waves | Frames / s | Interval mean | Interval worst | Render CPU | Forced frame | Draw calls |
|---|---|---|---|---|---|---|---|---|
| Full | 0 | none (no pulse) | 261.6 | 3.82 ms | 17.4 ms | 0.74 ms | 3.72 ms | 288 |
| Full | 0 | 8 held (`--wave-stress`) | 220.2 | 4.54 ms | 16.7 ms | 0.81 ms | 4.17 ms | 289 |
| Full | 0 | pulse running (2 live) | 231.4 | 4.32 ms | 16.1 ms | 0.80 ms | 3.78 ms | 308 |
| Full | 12 | pulse running (2 live) | 164.4 | 6.08 ms | 18.7 ms | 1.03 ms | 3.90 ms | 320 |
| Full | 48 | pulse running (2 live) | 197.8 | 5.06 ms | 16.8 ms | 0.85 ms | 3.74 ms | 356 |
| Light | 48 (textures) | pulse running, bands | 239.9 | 4.17 ms | 20.7 ms | 0.79 ms | 3.69 ms | 357 |

Against run 4 (before the change; Full 0 forced 5.6 ms, Full 48 7.5 ms,
Light 48 5.3 ms) nothing got slower; the forced frames of this run are lower
across the board, so the two runs differ by more than the change does. **What
the wave shader costs:** one draw call (288 -> 289 draw calls), and about
0.5 ms of GPU time per 1280x720 frame on the M4 with all eight slots full
(forced 3.72 -> 4.17 ms; section 9a measured 3.33 -> 4.14 ms), the same with
two fronts or eight: it is the fill of one board-sized rect. Render CPU stays
under 1.1 ms in every row. The pulse itself (moving particles, their marks,
the pill lights) adds about 20 draw calls (288 -> 308). The frame rate does
not order with the aura count here (12 auras slower than 48): the spread
between runs is larger than the auras' cost, as in runs 2-4.

Web, final check (same day, the "Showcase Web" export of this branch, headless
Chrome with ANGLE on Metal, WebGL 2, single-threaded build; a pulse started
with P and screenshots at 2.0, 2.9, 4.1 and 4.6 s). Every shader compiled:
the console has no shader error, only the two expected autoload errors of the
addons the preset leaves out. At 1280x720 the requestAnimationFrame rate is
60.2 fps (16.6 ms mean, 16.8 ms worst over 4 s), the readout said 58-59 fps,
render CPU 0.81-0.91 ms, 308 draw calls, worst frame 50 ms in its last 2 s
(one long frame, once a pulse started). Mid-pulse the Prism front runs left
along row 3 towards Echo (2.9 s) and Echo's rings spread from its pill
(4.1 s). With a 390x664 touch phone emulated (DPR 3) Auto chose Light; the
Light bands run (a soft cyan band leaving Prism at 2.9 s), 60.2 fps, 16.6 ms
mean, 16.8 ms worst. A real phone is still not measured.

## 9a. The sample pulse: real rules, light in sync, forward waves

The owner's notes on the first showcase: the particles did not meet the
operators, an operator's light was not in time with its particle, and the
light stayed a still patch round the pill. The sample board now plays a pulse
by the game's rules and sends the light forward across the board.

**Real rules** (`screens/look_showcase/showcase_wave.gd`, pure). A 5 x 4
miniature level in the game's level format: an Emitter at (0,0) sending two
Amplitude particles of density 2, Kin [+] at (1,0), Tide [-] at (4,0), Prism
[/] at (4,2), Echo [*] at (0,2), the Barrier at (2,1) and the Observer at
(0,3). `build()` places the operators with `GameSession.apply_action()` and
resolves one pulse with `resolve_pulse()`, as a tutorial demo does; every
particle, every change and every time is read from the TurnResult's event
log. What the log says: Kin merges the two into Amplitude 4 Dense (t 0.85 s),
Tide refines it (1.90 s), Prism splits it into Amplitude 2 and Frequency 2,
Fragmented (2.60 s), Echo copies each into four Excited particles of density
1 (4.00 s), and the Observer collects all four (4.18 s; the level is won).
The board draws each particle with its type, density and state marks (Dense
ring, Refined pale outline, Fragmented crack, Excited trail) where the log
puts it, 0.35 s per cascade step (Excited: two cells per step).

**Light in sync.** An operator's light is the StageLight envelope round each
arrival: it starts rising 0.5 s before, peaks AT the arrival (the test checks
within 1/240 s) and falls over 0.8 s; a second arrival while lit takes the
higher envelope, so it never dips. The pill's fill and sign follow it.

**Forward waves.** Each operate event sends one front per outgoing direction
(the incoming direction when the particle passes through). The crest leaves
the operator at the arrival, with the light's peak, and travels straight to
the board field's edge at 6 cells/s (particles: 2.9 cells/s, Excited 5.7, so
the crest leads every particle it is sent with; the test checks it on every
key of every output);
it carries the operator's character (Kin sparks, Tide field lines, Echo
rings, Prism cyan and pink rays), widens 0.09 cells per cell, fades from 30 %
of its way and is 0 at the edge. Full level: ONE additive shader
(`wave.gdshader`) on a board-sized rect with 8 front slots (a fixed loop that
skips an empty slot). Light level: the same maths per vertex, one triangle
array per front (16 x 4 quads), no shader.

**Safety numbers** (all in the unit test):
- At any fixed point a front's light is a constant times its time envelope:
  5 % to peak in 0.565 s, peak to 5 % in 0.695 s (both over the 0.5 s
  LIGHT_EASE_MIN); the test samples every 0.25 cell at 1/120 s and every
  point along each front's line at 1/240 s.
- Overlap: summed, then a soft knee at 0.9 of one peak that never passes 1.2,
  however many fronts meet (tested with 8 on one point; the Light level caps
  per vertex the same way).
- Brightness change: one front's peak is 0.2 linear light at Full (0.22 alpha
  at Light); the worst board-mean wave level during the pulse is 0.117 of one
  peak (t 2.84 s; a 0.1-cell grid every 0.02 s), the brightest point 1.14.
- Settings: a live front counts as lit, so turning reduced motion or high
  contrast on or off, or changing the graphics level, lets a front fall over
  0.8 s or rise over 0.5 s, never cut or shown in one frame (also in the
  gaps where a front outlives every operator light, such as 3.40-3.50 s).
  Between Full and Light both the shader and the bands draw while their
  gates cross.
- No red (every wave hue is 25-335 degrees or grey), no shake, no strobe: the
  texture is fixed in space and drifts at most 0.1 units a second.
- Reduced motion and high contrast: no wave and no aura; the pills still ease;
  under reduced motion the particles stand on the last cell they entered and
  step cell to cell (the outputs of Prism's split and Echo's copies stand
  apart on the operator's cell, and the collected particles rest 0.5 s on
  the Observer), and no pulse starts by itself.

**Why one rect and 8 slots (measured).** Apple M4, 1280x720, forced-frame
burst (`--seconds 4`), Full: no pulse 3.33 ms; mid-pulse, 2 fronts (`--pulse-at
2.9`) 4.13 ms; 8 fronts held across the whole board (`--wave-stress`) 4.14 ms.
The cost is the one rect's fill (about 0.8 ms), not the slot count, so the
eighth front costs what the second does, and the draw call count stays at one.
Light: no pulse 3.04 ms, 2 fronts 3.35 ms, 8 fronts 3.22 ms forced; the bands
are script work on the CPU, frame interval mean 3.07 -> 3.62 ms with 2 fronts
and 6.36 ms with 8 (22.4 ms before the bands got one triangle array per front
and a reach test per vertex). Real pulses have at most 3 fronts at once.

New command-line options: `--pulse-at T` (hold the pulse at T seconds) and
`--wave-stress`. Shots: `screens/look_showcase/shots/wave_full.png`,
`wave_echo.png`, `wave_reduced.png`, `wave_contrast.png`, `wave_light.png`,
`wave_stress.png`.

## 10. Owner answers and calls

Answers of the owner, 2026-11-24:

1. **Operator colours**: the page's set everywhere (board, tray, tutorial, HUD,
   result screen), meaning the colours of the aura shaders (`tintOf`: Kin
   `#ff7838`, Tide `#0fdb9e`, Echo `#6b78ff`, Prism `#ff5cad`). Where one fails
   a hard rule of `test_ui_style` the nearest passing value in the same hue
   family is taken and recorded. Measured (scratch scripts, CIE76 with the
   Machado simulation, the rules of `test_ui_style`): the page's set fails
   (stage.chaos 26° of hue from Echo; deuteranopia ΔE 12.4-18.7 to
   status.warn, accent, stage.fill; protanopia ΔE 10.5 star.fill to Tide;
   tritanopia 14.8 status.warn to Prism). The nearest passing set, recorded:
   **Kin `#ff901f`** (ΔE 18.8 from the page's, hue 30°: the largest move, an
   orange that stays orange), **Tide `#13c788`** (7.6), **Echo `#5672fb`**
   (4.1), **Prism `#f64ca0`** (4.7). Text contrast on `surface.panel`: 8.5,
   8.8, 4.8, 5.9. *Built (T1):* Echo `#5672fb` read only 4.31:1 as text on
   the high-contrast `bg.base` (`#1a1a1a`), so the build takes **Echo
   `#5a76fe`** (ΔE 3.2 from the page's, 1.7 from `#5672fb`), the nearest
   value found that passes every rule in both contrast modes;
   `test_operator_colours_from_the_page` checks the set. *T1 review:* that set is normal vision's; in colour-blind modes Echo was ΔE 6.3 from the Frequency particle (deuteranopia, protanopia), Kin 3.1 / 6.4 from Amplitude and Tide 8.8 from Frequency (tritanopia), and no value within ΔE 20 of the page's colour passes all modes at once (best: Kin 5.4, Tide 12.6, Echo 8.6). So each colour-blind mode has its own set, like the particles (`OP_COLORS_DEUTERANOPIA` / `_PROTANOPIA` / `_TRITANOPIA`, `op_color(op, mode)`): deuteranopia Kin `#ffa24e`, Echo `#998afc`; protanopia Kin `#ff7851`, Echo `#9f99ff`; tritanopia Tide `#21e4a5`; the others as in normal vision, each the nearest passing value in its hue family for that mode (ΔE 12-24 from the page's); `test_operators_are_far_from_particles_in_every_vision_mode` checks ΔE 15 to every particle and operator in every colour vision. The aura shaders keep the page's own light colours; only the
   flat identifying colour (`GameTypes.OP_COLORS`) is the recorded set.
   *T4 review:* the pill (board, tray, tutorial, hints, result screen) is an
   identifying surface too, so its page values (five fill stops, two sheens,
   idle glow) are rebased onto the recorded colour of each mode
   (`PillColors.rebase()`: hue, saturation and value relative to the page's
   body stop), so the lit body is exactly `op_color(kind, mode)` (Kin an
   orange, never the page's red next to Amplitude). Where a rebased value is
   still under ΔE 15 from a particle, the nearest passing value within 15° of
   hue is recorded in `PillColors.NEAREST_PASSING`: normal Kin light stop
   `#ffb03d` (was ΔE 9.4 from Decay); Echo idle glow deuteranopia `#9270e0`
   (9.3), protanopia `#997fdb` (7.7); tritanopia Kin light stop `#f0a81d`
   (11.6) and sheen `#d98fff` (8.3), Tide idle glow `#3ce69e` (9.5), sheen
   `#8fe5ff` (14.8) and shadow stop `#003d2d` (4.4).
   `test_pill_colours_are_far_from_particles_in_every_vision_mode` checks all
   of them in every colour vision.
2. **Graphics**: Full / Light, Full the default everywhere, with the one-time
   slow-frame switch to Light (section 5).
3. **Refused move**: the rose-red edge `#ff4d6a` (section 7).
4. **Reduced motion**: the grain stays visible but still. A rotated operator's
   aura turns with the pill; the floor fade uses the pill's real extent.

Calls of the controller (the owner may overrule them):

- **Violet glow**: off by default, as on the page.
- **Reflection**: the page's pill-only soft reflection under the board; it
  replaces the bottom-row mirror (`board_reflection.gd` goes).
- **Wave strength**: 0.2 linear light at the peak of one front, with the
  showcase's soft cap 1.2 where fronts overlap.
- **Pill content**: a pill on a board cell shows its sign only (and the
  direction chevron, which is a rule of the game).
- **Observer rings** (T4 review): the sample board's rings (0.34 / 0.22 of
  the cell) hold only an icon; the game's Observer holds its accepted types
  and its count, so the track is at 0.395 and the inner ring at 0.335, and
  `GridCell.observer_layout()` keeps the icons and the count inside the
  inner ring (the text shrinks, the icons draw in, only on cells too small).
  The waiting marks (larger, 0.05 of the cell) sit in a window that the
  track, the inner ring and the fill arc leave at the bottom, on board.bg.
- **High-contrast Barrier** (T4 review): `wall.fill` `#7a7a80`, 3:1 against
  the `#26262b` cell, so a Barrier is told by its fill as well as its hatch;
  the high-contrast board edges are in `UiStyle.CONTRAST_PAIRS_HIGH` and the
  cell pairs (text, focus ring, fill arc, marks on `cell.glass`, measured as
  drawn over board.bg) in `CONTRAST_PAIRS`.
- **Web and phones** (former question 5): Full is the default; the slow-frame
  switch is the safety net instead of a measurement before shipping.
