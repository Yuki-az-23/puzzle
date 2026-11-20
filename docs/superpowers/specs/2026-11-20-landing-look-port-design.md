# The landing page's look in the game: port design (draft)

Date: 2026-11-20. Status: draft for the owner. Nothing in the game has changed yet.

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
are in `screens/look_showcase/shots/` and are committed (there is no
`.gdignore` there, so the owner can open them; Godot adds a `.import` file
next to each when the editor next scans the project).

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
   SVG specification's own noise (`film_grain.gd`). Measured on a dark patch,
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
  page the pill is HTML, not a shader. Its gradients are the CSS ones; its
  inset shadows are close copies, not exact.
- `film_overlay.gdshader`: the page's CSS vignette and film grain in one quad.

## 4. Port plan, per component

| Component | Today | Port |
|---|---|---|
| Operators on the board (`operator_view.gd`) | glass pill drawn as a polygon, aura = one additive texture | pill = `glass_pill.gdshader`; aura = the operator's aura shader on a quad behind it, level from the same `StageLight`. The texture aura stays as the Light level. |
| Stage backdrop (`entropy_backdrop.gd`) | one shader: tint, violet radial, floor band, vignette, still grain, entropy patterns | the stage term becomes `stage_main`; the entropy patterns stay as they are. The floor reflection moves into the stage shader (the page's maths) and `board_reflection.gd` goes, or stays for pieces that are not operators (open question 4). |
| Grain | still, 0.03, off under reduced motion | the page's two grains: the stepping shader grain in the stage and the fixed film layer over the board. |
| HUD | Synth Console (chamfered boxes) | the page's language: pills, lines, mono labels, the gauge of the page. Phase 2 of the look spec, with these widgets as the model. |
| Menus | Synth Console | the same language. Phase 3. |

Order: board operators and stage first (one phase, behind the Graphics
setting), then the HUD, then the menus.

Open points of the board port: the aura functions assume an upright pill; a
rotated operator needs its quad turned (the floor fade then needs the pill's
real height above the floor). Aura quads reach about 1.3 cells past the pill,
so auras of neighbours overlap and add: the page never lights two at once.

## 5. The Graphics setting: Auto / Full / Light

- Where: Settings, the Display tab (or Motion & time, next to Reduced motion);
  one row of three choices, stored in `settings.cfg`. Default Auto.
- **Full**: aura shaders, stepping grain, floor reflection, tint wash.
- **Light**: no aura shaders: the existing textured glow instead. The grain
  does not step (the film layer stays). No reflection, no tint wash. The stage
  shader then does no work per operator.
- **Auto**: Light on a touch-only device (the rule `KeyHints` already has),
  Full otherwise. A later version could also drop to Light after slow frames,
  as the page lowers its own quality (index.html 2005-2015).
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
- High contrast: a wider edge with a white line inside, no glow.

## 8. Reduced motion and high contrast

| | Full | Light | Reduced motion | High contrast |
|---|---|---|---|---|
| Aura | shader | texture | none | none |
| Lit pill fill | yes | yes | yes | flat colour, white edge |
| Shader grain | steps 14 / s | still | still | none |
| Film grain, vignette | yes | yes | yes | none |
| Floor reflection | yes (landscape) | no | no | no |
| Emitter breath, halos | yes | yes | no | no |
| Stage | page shader | page shader, no operators | page shader, frozen at t = 7.3 | flat `bg.base` |

Reduced motion in the showcase is stricter than the page (which keeps a still
aura). Two things differ from today's look spec and need the owner's yes: the
grain stays visible under reduced motion (still), and the grain steps at Full.

Safety: the stepping grain is the only fast element. Its size is the page's:
0.026 of full scale on black, at most 0.071 on white, per pixel, mean zero. It
is never raised. Every light is eased over 0.5 s or more. The page's constant
full-screen tint of a lit operator is divided by the number lit, so several
operators cannot make a full-screen change.

## 9. Measured numbers

Machine: Apple M4, Godot 4.6.2, GL Compatibility ("OpenGL API 4.1 Metal"),
vsync off, 5 s after a 1.5 s warm-up, the editor open beside it. Stress = that
many extra auras lit over the board.

| Window | Level | Auras lit | Frames / s | Mean frame | Worst frame |
|---|---|---|---|---|---|
| 1280x720 | Full | 0 | 327 | 3.06 ms | 15.2 ms |
| 1280x720 | Full | 4 | 362 | 2.77 ms | 17.2 ms |
| 1280x720 | Full | 12 | 376 | 2.66 ms | 14.2 ms |
| 1280x720 | Full | 24 | 341 | 2.93 ms | 12.5 ms |
| 1280x720 | Full | 48 | 290 | 3.45 ms | 10.9 ms |
| 1280x720 | Light | 48 (textures) | 330 | 3.03 ms | 13.6 ms |
| 1280x720 | Full, single pass | 4 operators | 325 | 3.08 ms | 17.3 ms |
| 2560x1440 | Full | 0 | 271 | 3.70 ms | 16.3 ms |
| 2560x1440 | Full | 48 | 114 | 8.81 ms | 13.2 ms |

Reading: at 1280x720 this machine is limited by the script, not by the
shaders (0 to 24 auras are within the noise). At 2560x1440, 48 auras cost
about 5 ms, about 0.1 ms each. **This says nothing yet about a phone or about
WebGL**: the web export and a real phone have not been measured. The showcase
prints the same line anywhere it runs:

    $GODOT --path . res://screens/look_showcase/look_showcase.tscn -- --stress 24 --seconds 8 --quit

## 10. Open questions for the owner

1. **Operator colours.** The showcase uses the page's colours (Kin orange,
   Tide green, Echo blue-violet, Prism pink to cyan). The game's decision 2
   keeps `#f59e0b / #06b6d4 / #ec4899 / #10b981`: Echo and Prism would swap
   their hue families. Which set wins? The aura colours are constants in the
   page's functions; game colours would mean changing them.
2. **Violet glow.** The page's stage has none. The showcase adds the game's
   violet in the form of the page's face glow, with a toggle. Keep it?
3. **Grain under reduced motion**: still (as the page), or off (as the game
   does today)?
4. **Reflection**: the page reflects only pills (a soft shape under the floor
   line, not a mirror). The game mirrors every piece of the bottom row. Which?
5. **Web and phones**: the port needs one measurement on the web export and on
   a real phone before Full can be the default anywhere but desktop.
6. **Rotated operators**: does the aura turn with the pill, or stay upright?
7. **Pill content**: the page's pill has a sign, an icon, a name and two
   words. A board cell has room for the sign only. Is that enough?
