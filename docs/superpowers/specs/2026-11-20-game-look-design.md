# The landing page's look in the game: "Dark Stage" (design)

Date: 2026-11-20. Status: approved and built in part (Phase 1 the board, Phase 2 the HUD in
part, Phase 3 the splash and title; see section 8 and the visual style spec
section 9). Two shader loops of section 7 still wait for the owner's yes.
Rulings: design spec 15.26. Amends: visual style spec section 9.
Reference: the landing page on `master` (`docs/landing/index.html`, the
"dark stage" version; the copy on the `portrait-layout` branch is the older
Mono page and is not the reference) and its shader references in
`.superpowers/landing/refs/` (12 chrome face, 13 dash field, 14 and 15 pill
auras with a floor reflection).

## 1. Intent

The landing page has a look that the owner likes: a near-black stage, glass
pills that fill with light, soft auras, a floor that reflects, grain, lean
words and no bordered boxes. The game still uses the "Synth Console" look
(visual style spec, 2026-11-17): chamfered bordered boxes, a violet accent,
scanlines. A player who comes from the landing page should feel they have
walked onto the same stage.

The owner's answer to "what should the look make players feel": it should
**"become part of the play itself. The board and everything on it."** So the
light does not only sit in the background. It lives in the actors: an
operator lights up when a particle passes through it, a particle carries its
own light, an Observer keeps the light it collects, and a solved board ends
glowing. The pulse is a soft wave of light, never a laser (creative brief).

## 2. Goals, non-goals, anti-goals

Goals:

- The board, the HUD and the menus share the landing page's stage: dark,
  lit by its actors, no bordered card boxes.
- Light follows play: it rises where a particle acts and fades after it.
- Every accessibility rule of the game holds in every mode (section 4).
- A phone runs it at the board's current cost plus a few quads per light.

Non-goals:

- No change to rules, levels, the simulation or the event log. This is
  presentation only (board, HUD, menus, `UiStyle`).
- No new screens and no new layout. Positions, sizes, focus order, compact
  and upright layouts stay as they are; only how things are drawn changes.
- The landing page itself does not change.
- The warm "paper" look of the story (story Phase 5) is not part of this.
  The owner's ruling: **dark stage now, paper later**, as a "new day" change.
  This design keeps that open by drawing everything from `UiStyle` tokens.

Anti-goals (a failure even if it works):

- Anything that flashes, strobes or pops: every glow rises and falls over at
  least 0.5 s (the landing page's rule; WCAG 2.3.1; trauma-affected players).
- Red alarms for imbalance. Imbalance is gentle tension.
- Colour as the only cue. Particles keep their shapes (spec 14.3; their
  fill patterns are the high contrast drawing since spec 15.33, amended
  2026-11-27), operators their symbols and direction arrows, focus its shape.
- A busy board that hides what the player must read: cell kinds, counts,
  directions, the cursor.
- A look that only works on a desktop GPU.

## 3. Decisions made with the owner (2026-11-20)

1. **Board direction A, "Glass pills and auras"** (mockups B "dash field"
   and C "dark until a particle lights it" were shown and not chosen).
2. **Operators keep the game's colours** (Kin amber `#f59e0b`, Tide cyan
   `#06b6d4`, Echo pink `#ec4899`, Prism green `#10b981`), not the landing
   page's hues: the landing page's Kin orange-red sits on the red particle,
   and the game's colours already pass the colour-blind distance tests.
   (Proposed by the implementer, not objected to.)
   **Superseded 2026-11-24** by the owner's answer 1 in the port design
   (`2026-11-20-landing-look-port-design.md`, section 10; spec 15.31): the
   operators take the landing page's colours, each moved to the nearest value
   that passes `test_ui_style` (Kin `#ff901f`, Tide `#13c788`, Echo
   `#5a76fe`, Prism `#f64ca0`; colour-blind modes have their own set, spec 15.31).
3. **Dark stage now, paper later.**
4. **Phase order: the board first**, then the board frame (HUD, backdrop),
   then the menus. The original order (menus first) was turned around so the
   part the owner cares most about is proven first, on phones, before the
   rest follows it.
5. **The title and HUD mockup is the right direction**: every control a
   glass pill, focus a pill filled with warm light, the HUD floating on the
   stage with no rail panel, the gauge from Basis (warm) through a white
   Equilibrium band to Overlord (violet) with a diamond marker.
6. **Drawing approach 3, hybrid** (section 5).
7. **Soften the board's existing effects** in Phase 1 (section 7): no red
   flash, no shake, no pop.
8. **A mixed look between phases is fine**; each phase may ship on its own
   (section 10, tokens per phase).
9. **Merge first.** Before Phase 1 starts, `master` (story names Emitter and
   Observer, the dark-stage landing page) and `portrait-layout` (the upright
   layout the tests need) are merged into one branch. The merge is its own
   step that the owner approves; it renumbered the story section of the
   design spec to 15.27 (15.25 is the portrait layout; 15.26, this ruling,
   keeps its number). Phase 1 is
   planned on the merged code.

## 4. Constraints

- **Contrast**: every `CONTRAST_PAIRS` entry passes in both contrast modes
  and every colour-blind mode (4.5:1 text, 3:1 edges, focus and graphics).
  Text on the stage sits on calm dark shading (the landing page's "calm"
  backings), never on a light aura.
- **Colour-blind distance**: each `CHROME_ACCENTS` token stays at least
  ΔE 20 (CIE76, Machado simulation) from every operator and particle colour
  in every vision mode, and a saturated one at least 30° of hue away;
  accent and focus ring differ by `ACCENT_FOCUS_MIN_RATIO`.
- **Glow, grain and the reflection are off in high contrast and under
  reduced motion** (the rule that covers glow and scanlines today now
  covers all three).
  **Superseded 2026-11-24** for the grain (owner's answer 4, port design
  `2026-11-20-landing-look-port-design.md` sections 8 and 10): under reduced
  motion the grain stays visible but still; it steps 14 times a second only
  at the Full graphics level and is still at Light; in high contrast there
  is none. Glow, auras and the reflection stay off in high contrast and
  under reduced motion (`LookLevel`, `src/ui/look/look_level.gd`).
- **Sizes**: targets at least 44 px and text at least 12 px, at 1280x720,
  compact 960x540 and upright (390x664, 360x560).
- **The web export** is single-threaded GL Compatibility and runs on phones:
  no per-pixel light loops, no second viewport, no screen-reading shader
  (`hint_screen_texture`), no post-process pass.
  **Amended 2026-11-24** (port design section 6, approved by the owner with
  the answers of its section 10): no per-pixel loop in any shader, except
  the small fixed loops listed under **Light budget** in section 7. The
  owner approved two: the four aura shaders' loops (Full graphics level
  only) and the stage shader's loop over at most 8 pills with an early out.
  Two more ship and are listed there as **waiting for the owner's
  confirmation**: the wave shader's loop over 8 front slots (Full only) and
  the 2-step calm-backing loop that every aura quad (Prism's too) and the
  stage run. The rest of this rule holds.
- **Languages**: every text the player reads or hears goes through `I18n`
  into every catalog. This design adds no new text; a builder who adds an
  accessible description adds it to all catalogs in the same change.
- **Right to left**: the board, the stage and the reflection stay pinned
  left to right as today.
- `addons/` is never edited.

## 5. Approaches considered

1. **One board shader** draws cells, every aura, particle glows and the
   reflection, fed the light positions as uniforms. Few draw calls, one
   place to tune; but its cost is board pixels x lights (the landing page's
   problem), it duplicates what the nodes draw (cursor, ghost, mistake
   markers), and every mode becomes a flag inside one large shader.
2. **All nodes, reflection through a second viewport.** Fits the node tree,
   but the viewport roughly doubles the board's drawing on phones and is
   awkward in GL Compatibility.
3. **Hybrid (chosen).** The backdrop shader that exists today also draws the
   static stage (tint, floor, vignette, glass cells as one pass). Actors stay
   the nodes they are. Auras, halos and trails are additive quads with small
   pre-made gradient textures (one texture read per pixel, no loop). The
   reflection is the actor quads drawn again, flipped and faded, with no
   viewport. Cost: about today's board plus a few quads per lit operator.
   Trade-off: the auras are simpler than the landing page's hand-written ray
   shaders; that is the price of the phone budget.
   **Superseded 2026-11-24** in part (port design sections 5 and 6): at the
   Full graphics level each lit operator's aura is the landing page's own
   aura shader on its own quad; the gradient textures are the Light level's.
   The reflection is the stage shader's pill-only floor reflection, not
   actor quads drawn again.

## 6. Landing element -> game counterpart

| Landing page | Game | Phase |
|---|---|---|
| Stage shader: tint, vignette, floor, grain | `EntropyBackdrop` grows a "stage" layer under the board on every level (today it is hidden without entropy) | 1 |
| Glass pill, idle (black glass) | Operator tile on the board and in the tray; every button in the HUD and menus | 1, 2, 3 |
| Pill filled with light (active) | An operator a particle is passing through; the focused control; Pulse | 1, 2, 3 |
| Per-operator aura (Kin gathers, Tide draws back, Echo rings, Prism rays) | One aura texture per operator kind, shown while it acts | 1 |
| Floor reflection | Actors drawn again, mirrored under the board, where the layout has room | 1 |
| Calm dark backings behind text | Status line, banner, flash, tutorial captions | 2 |
| Basis -> Equilibrium -> Overlord gauge with a diamond | `EntropyGauge` | 2 |
| Chrome face, dash field | Not carried over (option B was not chosen); the creator splash keeps its own drawing | - |
| Cyan-to-amber CTA gradient | Not carried over: cyan and amber sit on the blue and yellow particles. The filled pill uses warm "Solus" light instead | 2, 3 |
| Solus light `#fff4e0` | Focus fill and the light an Observer keeps | 1, 2, 3 |

**Superseded 2026-11-24** in part (port design sections 5 and 9, and the
section 5 and 7 amendments here): three rows are no longer true as written.
*Stage shader*: the game's stage is the page's `stage_main` (tint,
vignette, floor, grain), but its grain steps 14 times a second only at the
Full graphics level and is still at Light and under reduced motion; in high
contrast the stage is flat. *Per-operator aura*: at Full each lit
operator's aura is the page's own aura shader on its own quad; the textures
are the Light level's. *Floor reflection*: the stage shader's pill-only
floor reflection (`u_reflect`), at Full, in landscape, where there is room
(`StageLight.reflection_shown()`), not actors drawn again.

## 7. Phase 1: the board and its actors

Everything here lives in the board's existing layers (`GridContainer`,
`OperatorLayer`, `CrystalLayer`, `ParticleLayer`, the overlay) and in
`EntropyBackdrop`. Node names of spec 11.1 stay.

**Cells** (`grid_cell.gd`): dark glass, no border box. A cell is a rounded
square fill with a faint top highlight (`surface.cell` to a lighter top) and
a 1 px inner edge in `line.grid`. Walls stay solid and clearly different
(`surface.wall`, no glass highlight). The keyboard cursor is a pill-rounded
ring in `focus.ring` with a soft warm halo; in high contrast the ring is
wider and has no halo. Sources and collectors keep all their content
(arrow, particle icon, counts).

**Emitters** (source cells): a small orb in the particle's colour that
breathes (one breath per 6 s, alpha changes only); still under reduced
motion. The particle icon and count stay on the cell.

**Observers** (collector cells): a ring that fills with light as particles
arrive (fill = delivered / required), in warm Solus light, with a soft halo
when complete. Accepted types and counts stay as text and icons. A solved
board ends with every Observer glowing; the perfect-turn flood of
`CrystalField` stays and is retinted to fit.

**Operators** (`operator_view.gd`, `draw_operator()` shared with the tray and
the ghost): a glass pill in the cell, black glass with a tint of the
operator colour at the bottom when idle, its symbol in `text.primary`. The
facing direction stays drawn (a chevron on the pill's rim in the facing
direction, at least 3:1 against the cell). When the operator **acts** on a
particle during the replay (the events it flashes for today; a plain
`KIND_PASS` does not light it, so light means "it did something") the pill
**fills** with its colour (a vertical gradient from Solus light at the top),
the symbol turns dark, and its **aura** shows: one additive quad with that
kind's gradient texture (Kin: drops gathering inward; Tide: lines drawn
back; Echo: rings; Prism: rays). Fill and aura rise over 0.5 s
(`LIGHT_EASE_MIN`) and fall over 0.8 s. A replay step is shorter than that
(`STEP_SECONDS` 0.35 s), so the light keeps rising from where it is: an
operator hit again while lit never dips, it carries on to full and its fall
starts after its last hit. The selected operator keeps a clear border shape
as today (selection is never only light).
**Superseded 2026-11-24** in part (port design sections 4, 5 and 10): the
pill is the landing page's glass pill (`glass_pill.gdshader`, colours from
`PillColors`), and its aura depends on the Graphics setting: at Full it is
the operator's own landing-page aura shader (`aura_kin` / `aura_tide` /
`aura_echo` / `aura_prism.gdshader`) on one additive quad; at Light it is
the gradient texture quad described above (`LightTextures.aura()`). The
rise and fall times are unchanged.

**Particles** (`particle.gd`): shapes, patterns, sizes and states stay
exactly as spec 14.3 and today, and so does what their light means: the
halo's strength still shows density (none at density 1, Dense brightest)
and the trail still marks Excited only. *(Builder check call: the new light
is added without taking a state's cue away.)* Added for every particle: a
small bright core inside the shape (the particle "carries its own light"
even at density 1; it keeps 3:1 against the shape's fill). Changed in look,
not in meaning: the halo becomes a soft additive gradient quad (still driven
by `halo_alpha()`, so high contrast and reduced motion turn it off as
today) and the Excited trail becomes 4-6 fading halo copies along the path
(none under reduced motion, as today).

**Amended 2026-11-27** (spec 15.33, approved by the owner with the mock
`.superpowers/mocks/2026-11-26/particles.html`): outside high contrast a
particle is a glass bead. Its shape, size and states stay and so does what
its halo means, but the fill pattern and the core are drawn in high contrast
only (there the paragraph above still holds), the Excited trail of halo
copies becomes two droplets behind the bead (bead quads, not light), a lead
particle sends out thin rings, an operator's action is shown on the bead
itself, and two particles of different types that meet share a little
colour. Section 11's Particle row and the Light budget below are amended
with it.

**Reflection**: a `BoardReflection` node under the grid draws the operator
pills, their lit fills, the Emitter orbs and the Observer rings again,
mirrored about the board's bottom edge, at 20-25 % alpha, faded to nothing
over about one cell height. It uses only space that is already empty below
the board; it never shrinks the board. Hidden in the upright layout, in
high contrast, under reduced motion and when less than half a cell of space
is below the board.
**Superseded 2026-11-24** (port design section 10, controller's call
"Reflection"): `BoardReflection` is gone. The reflection is the landing
page's pill-only soft floor reflection, drawn by the stage shader
(`u_reflect`), only at the Full graphics level, only in landscape and only
with room below the board (`StageLight.reflection_shown()`); it eases in and
out, never cut.

**Stage** (`EntropyBackdrop`): it always shows now. A new "stage" term under
the entropy patterns: a dark tint with a faint violet centre, a vignette, a
faint warm floor band below the board, and static grain. On entropy levels
the existing order / balance / chaos patterns draw on top as today, with
their rules unchanged. Grain is a static texture (not animated). In high
contrast the stage is flat `bg.base`; under reduced motion it is still and
without grain.
**Superseded 2026-11-24** (port design sections 5, 8 and 10, owner's answer
4): the stage is the landing page's (`board_stage.gdshader`, the page's
`stage_main` with the entropy patterns over it), with no violet centre
(`u_violet` 0, as on the page). Its grain steps 14 times a second at the
Full graphics level and is still at Light and under reduced motion, where it
stays visible; `FilmLayer` adds the page's vignette and fixed film grain.
In high contrast the stage eases to flat `bg.base` (never cut). Which parts
are drawn at each level is decided only by `LookLevel`.

**Existing effects are softened** (owner, 2026-11-20). The board's current
effects follow the same rules as the new light:
- The Overlord ending loses its red `COLOR_OVERLOAD` flash and its screen
  shake. Instead, violet chaos light rises over the board over at least
  0.5 s and settles.
- A rejected or lost particle no longer flashes its cell red. A lost
  particle's cell keeps its grey mark, fading in over 0.5 s; the outcome is
  still written and announced as today. No red, except the refused-move
  edge (look port design section 7, 2026-11-24): a refused placement or
  particle shows a `board.refused` (#ff4d6a) edge on the cell's own
  rounded square that rises over 0.5 s and falls over 0.8 s, with a glow at
  most 40 % of a halo, never a dot or a shake; a still edge for 1.3 s under
  reduced motion; a wider edge with a white inner line in high contrast.
- Placing an operator makes no pop or flash: the pill fades in over 0.5 s
  and keeps its place (no scale bounce).
- Merge, shatter, ping and fragment bursts keep their shapes and what they
  mean, but their light rises over 0.5 s, carries no red, and counts toward
  the light budget below.
- Screen-reader texts, sounds and vibration (spec 15.18) do not change.

**Light budget** (a rule the tests check): at most one aura per operator,
shown only while lit; at most one halo plus the trail per particle; no
per-pixel loop in any shader; no `SubViewport`, no `hint_screen_texture`.

**Amended 2026-11-24** (port design section 6, approved by the owner with
the answers of its section 10): "No per-pixel loop in any shader, except the
four aura shaders, whose loops are small and fixed, run only at the Full
graphics level, only on the aura's own quad, and only while that operator is
lit", and the stage shader's loop over at most 8 pills with an early out.
The counts as they ship (checked against `src/ui/look/` on 2026-11-26):

- **Aura shaders** (`aura_*.gdshader`, functions in `aura_*.gdshaderinc`):
  Kin 2 (`aura_kin.gdshaderinc`, `k < 2`, two ray streams), Tide 2
  (`aura_tide.gdshaderinc`, `j < 2`, two streamline sets), Echo 3 x 2
  (`aura_echo.gdshaderinc`, `j < 3` ghost copies, each `s < 2` sides: six
  ghost pills), Prism none. `tests/unit/test_shader_loops.gd` holds this
  list and fails any other loop. All four share `aura_quad.gdshaderinc`, which adds one more
  fixed 2-step loop over the page's calm backings (`u_calm[2]`; a slot with
  z <= 1 is skipped at once, and the game sends none), so a Prism quad also
  runs that 2-step loop. The approved wording counts Prism as none and does
  not name this calm loop: **it waits for the owner's confirmation**, with
  the wave loop below. Each aura's loop runs only inside
  `act > 0.002 && R < 4` and after its function's own early return
  (`d` beyond 2.6-3.0 pill units). The quad exists only once an aura has
  been shown at Full, and is visible only while its operator is lit and the
  Full gate is open (`operator_view.gd`); after a change away from Full
  while lit, the gate falls over `StageLight.FALL_SECONDS` (0.8 s) so the
  light is not cut, and only then is the quad hidden. In high contrast or
  under reduced motion it is shown only during that fall (at most 0.8 s
  after a switch while lit), never otherwise.
- **Stage shader** (`board_stage.gdshader` through `stage_main.gdshaderinc`):
  a loop over `STAGE_PILLS` = 8 pill slots that skips an empty slot at once
  (`continue`), plus the same 2-step calm loop (`stage_main.gdshaderinc`;
  not in the approved wording either, so **it waits for the owner's
  confirmation** too). It runs at every level but high contrast (at a full
  `u_flat` the stage is not computed). At Light and under reduced motion
  the backdrop sends no pills once its operator and reflection gates have
  fallen (`entropy_backdrop.gd` `_push_stage()`: over at most
  `StageLight.FALL_SECONDS`, 0.8 s, after a switch away from Full); from
  then on every slot is skipped at once. The Full-only aura branch inside it (`STAGE_AURAS`) is
  compiled only into the showcase's reference shader, not the game's.
- **Wave shader** (`wave.gdshader`): a loop over `LookWave.WAVE_SLOTS` = 8
  front slots that skips an unused slot at once. Only at the Full graphics
  level (Light draws vertex bands, no shader), only while a front is alive
  (the rect is hidden otherwise), with the same gate fall of at most 0.8 s
  after a change of level. This loop is described in the port design
  (section 9a) but is not named in the approved wording of its section 6:
  **it waits for the owner's confirmation** as part of this exception.

**Amended 2026-11-27** (spec 15.33): "at most one halo plus the trail per
particle" becomes, per particle: at most one halo (strength from
`halo_alpha()`, as before); up to 3 thin ring quads at Full and 1 at Light,
on the lead of a stack only (2 per lead above 20 particles on the board, 1
above 36; at most 1 on a bead under 9 px, none under 6 px), none under
reduced motion, in high contrast or on an icon; and 2 droplets behind an
Excited bead in place of the trail's halo copies (they are not light and
are not counted). On the board as a whole: at most 6 meetings alive at Full
and 3 at Light (each a thread and two faint halos at Full, the halos only at
Light), none under reduced motion or in high contrast. The four operator
effects that replace the merge, shatter, ping and fragment bursts are
ordinary spawner effects: they count toward the dozen lit effects, and each
lives 1.5 s (rise 0.5 s, hold 0.5 s, fall 0.5 s) so that it peaks on the
landing. What Tide leaves behind (a ghost or a shed ring) is at most 8
alive. Every one of these is a textured quad from one committed atlas: no
shader and no shader loop is added, no `SubViewport`, no
`hint_screen_texture`, and `tests/unit/test_shader_loops.gd`'s list does not
change. The numbers are the plan's; the task that builds each part measures
it and corrects this paragraph if it ships another number.

**Measured 2026-11-27** (particles plan, task T5: is one shared drawing
layer for all particles needed?). **No: each `Particle` keeps drawing
itself** (the plan's stage A), and the three shared items (`Lights`,
`Beads`, `Digits`) were not built. How it was measured: level 25 played
through `main.tscn` with its stored solution, vsync off, on a desktop
(Apple M4, Compatibility renderer, a window with a display), once as it is
and once with every `Particle` node hidden, so the difference is what the
particles cost. Canvas draw calls are
`Viewport.get_render_info(RENDER_INFO_TYPE_CANVAS,
RENDER_INFO_DRAW_CALLS_IN_FRAME)`; a frame is the time between two
`process_frame` signals; "busiest" means the frames with at least two
thirds of the most particles alive.

| Level 25, 1280x720 layout (2560x1440 pixels) | Particles alive | Draw calls, busiest (median) | Without particles | Frame, busiest (median) | Without particles |
|---|---|---|---|---|---|
| Stored solution, Full | 15 | 1492 | 1458 | 8.0 ms | 7.4 ms |
| Stored solution, Light | 15 | 1496 | 1461 | 8.0 ms | 7.5 ms |
| + 60 debug particles (12 stacks of 5), Full | 73 | 1743 | 1510 | 10.2 ms | 6.9 ms |
| + 60 debug particles, Light | 73 | 1744 | 1512 | 9.5 ms | 6.6 ms |
| + 60 debug particles, Full, 390x664 phone layout | 73 | 1453 | 1222 | 7.7 ms | 4.4 ms |

What the numbers say:

- A particle costs 2.3 to 3.2 draw calls and about 0.045 ms a frame on this
  machine (3.3 ms for 73). The cost is the same in the small window, so it
  is work on the CPU (the `_draw()` scripts and their commands), not pixels.
- The board without any particle already makes about 770 canvas draw calls
  while a wave is planned (620 upright) and about 1,460 during a replay.
  The particles of a real level are about 2 % of the replay's draw calls,
  and 73 particles are 13 %. One shared layer could save at most those,
  and it would still build every quad in GDScript each frame.
- `GraphicsGuard` did not switch in any run, and every median is far under
  `FrameBudget.BUDGET_SEC` (25 ms).

**Not measured: the web build on a phone.** No phone was at hand for this
task, and a desktop's frame time says little about one. The phone check on
level 25 (plan task T11, a human step) is still owed. If a phone is slow
there, look at the board's other 1,460 draw calls before the particles; the
shared layer is worth building only if a phone profile shows the particles'
own `_draw()` time as the cost with far more particles than the stored
solutions ever hold (18).

**Board colours**: the board's own colours in `game_types.gd`
(`BOARD_BACKGROUND`, grid lines) move into `UiStyle` tokens (`board.bg`,
`line.grid` already exists) so paper can replace them later.

## 8. Phase 2: the board frame (HUD and backdrop)

- **No rail panel**: `HUD` panels lose their boxes; the HUD floats on the
  stage. Text that needs it gets a calm backing: a soft dark radial shade
  behind it (a `UiStyle` box kind `&"calm"`), never a bordered box.
- **Buttons are glass pills** (section 9). Pulse is the one filled pill
  (warm light), the other buttons are black glass.
- **Focus** *(builder check call)*: the `focus.ring` ring always stays, drawn
  around the pill with a `focus.gap`, so focus is a shape on every control,
  filled or not. A black-glass pill with focus also brightens its fill and
  gets the soft warm halo; a filled pill (Pulse, a selected tab) keeps its
  fill and gains the ring and halo. In high contrast: the yellow ring only.
- **Gauge** (`EntropyGauge`): Basis (warm order) through a white
  Equilibrium band to Overlord (violet chaos), with the diamond marker. The
  band edges are drawn lines (not colour only); the "more order / more
  chaos" arrow stays. `gauge.order` / `gauge.chaos` change from today's blue
  and red to warm and violet; candidates the landing uses: `#d6ae72` and
  `#b9a0ff`, adjusted until the tests pass.
- **Tray**: the same operator pills as the board; key numbers as today.
- **Wave indicator, timer, rewind, combo goals, star marks**: same layout;
  pills and the stage's colours; LEDs and pips light in Solus.
- **Banner, flash, dialogs, tutorial stage**: dark glass with calm backing,
  no bordered panel; the tutorial demo board uses the Phase 1 look.

**Phase 2 status (2026-11-22).**
- *Done, first slice* (portrait info strip): the strip's calm backing
  (`UiStyle.calm_box()`, `CalmShadeBox`), the language button as a glass
  pill, pips, star marks and LEDs in `light.solus`.
- *Done, second slice* (control panel and tray, both forms): the landscape
  rail (`PanelRail` / `PanelRailCompact`) and the portrait `ControlPanel`
  are the calm backing with the old padding; the rail's scanlines are gone.
  Rotate, Remove, Hint, Restart, Menu, Settings, the mistakes toggle and the
  two rewind buttons are black-glass pills (`UiStyle.pill_button_box()`,
  `GlassPillBox`), Pulse the one filled pill (new token `stage.fill` fill,
  new `on.stage` ink, a warm breathing halo while planning). A pill's
  corner radius keeps its padded content inside the round
  (`GlassPillBox.radius_for_pads()`): a 44 px rail button is a capsule,
  the rewind buttons and the tray's operator pills are rounded rectangles
  (the tray's corner key number stays inside). Each pill keeps the minimum
  size of the chamfered box it replaced, so the 1280x720 and 960x540 rail
  sizes and the tablet layouts do not change. Focus as above (ring + gap
  always; glass brightens and gets a `light.solus` halo; filled keeps its
  fill; high contrast and reduced motion: the ring only). The focus box is
  drawn over the state box, so it paints no fill, edge or highlight: glass
  brightens by a faint lift (`PILL_LIFT_ALPHA` of `glass.highlight`), and a
  disabled or pressed pill keeps its look with focus. Disabled: half
  alpha, no highlight, a faded dashed edge (`PILL_DISABLED_DASH`, a shape
  cue); Pulse hollow and dashed. Pressed: a heavier `light.solus` edge.
  The tray's pills have a small corner radius (`OperatorTray.PILL_RADIUS`)
  so the corner keycap clears the edge at its heaviest. The status line and the timer text are the new
  `stage.ink`; the timer's ring and the rewind pips light in `light.solus`.
  Rules in `tests/unit/test_hud_pills.gd`.
- *Next*: the gauge colours (`gauge.order` / `gauge.chaos`), the banner and
  flash, the dialogs and the tutorial stage.

## 9. Phase 3: the menus

Creator splash, title, level select, settings, result screen: same layouts,
same focus order, same tab rules (LED on the selected tab), same flip of the
result cards. Changed: the stage behind them (the same stage term as the
board, without the board), every button and tab a glass pill, cards and
setting rows as dark glass with no bordered box (their outline token
`line.control` stays where the rule needs an edge: tabs, cards, rows, so the
3:1 edge rule still holds), the title's operator tiles as pills that breathe
their aura one at a time. The creator splash keeps its drawing and its two
tokens.

**Phase 3 status (2026-11-27).**
- *Done, creator splash*: Dark Stage, no box, on `board.bg`; Continue the
  filled pill; the drawing keeps its two tokens.
- *Done, first slice* (the title and its play data cards; plan
  `entry-menu`, mock `.superpowers/mocks/2026-11-26/title.html`): the
  board's ground (`EntropyBackdrop`, no floor) and `FilmLayer`; the brand
  symbol; Play the filled pill, the other menu buttons black glass
  (`UiStyle.BUTTON_GLASS`); the language bar one glass pill with a
  `light.solus` ring and LED on the active flag; a stage band (SIDE
  sideways, TOP upright, QUIET when there is no room or at Light) where
  two pulses of the real rules pass each other through four upright pills
  (`TitleStage`, `TitleStageView`, played by `LogReplay`), a still picture
  under reduced motion and in high contrast; `GraphicsGuard` watches the
  title too. The cards: a `calm.shade` scrim, a calm card (high contrast:
  a 2 px `line.control` edge), glass buttons, `stage.ink` text. The
  "operator tiles that breathe their aura one at a time" became the QUIET
  row of pills that light in turn. No token changed (`accent`,
  `action.primary`, `bg.base` stay for the Synth Console screens).
- *Next*: level select, then settings, then the result screen; the token
  changes and the fold of `stage.fill` into `action.primary` come with the
  last of them.

## 10. `UiStyle` tokens and boxes

New and changed tokens (both `TOKENS_NORMAL` and `TOKENS_HIGH_CONTRAST`;
`COLOR_BLIND_OVERRIDES` only for `CHROME_ACCENTS`):

| Token | Today | Dark Stage | Note |
|---|---|---|---|
| `bg.base` | `#05060a` | `#040405` | landing base |
| `board.bg` (new) | `game_types` `#0a0a1a` | `#030304` | the board's ground |
| `surface.glass` (new) | - | white at 2-8 % over the stage | pill and cell fill |
| `glass.highlight` (new) | - | white at 15-20 % | pill top edge |
| `light.solus` (new) | - | `#fff4e0` | focus fill, Observer light |
| `accent` / `action.primary` | violet `#b17cff` | warm gold, candidate `#e8c48a` | filled pill; must pass the ΔE and accent/focus rules |
| `action.pulse` | lime `#a8f04a` | same as `action.primary` | Pulse is the filled pill |
| `gauge.order` / `.text` | blue | warm, candidate `#d6ae72` | |
| `gauge.chaos` / `.text` | red | violet, candidate `#b9a0ff` | no red alarm |
| `text.primary` | `#eef0ff` | `#f1f3f1` | landing ink |
| `focus.ring` | white | white (high contrast: yellow `#ffe14d` as today) | |

**Tokens per phase** (owner: a mixed look between phases is fine, and each
phase may ship to the public test site on its own). So a phase never
recolours a screen it has not reached:
- Phases 1 and 2 add the new tokens (`board.bg`, `surface.glass`,
  `glass.highlight`, `light.solus`, and a new `stage.fill` for the filled
  pill) and use only them on the screens they cover.
- `gauge.order` / `gauge.chaos` change in Phase 2 (the gauge is HUD).
- `accent`, `action.primary`, `action.pulse`, `text.primary` and `bg.base`
  change in Phase 3, when the last Synth Console screen goes; Phase 3 then
  folds `stage.fill` into `action.primary`.

If a candidate fails `test_ui_style.gd` the builder adjusts its lightness
first and its hue second, and records the value in the visual style spec
3.1. If warm gold cannot pass next to Kin amber and the yellow particle, the
fallback is: the filled pill uses `light.solus` and gold is used only for
its halo.

**Boxes**: a new `GlassPillBox` (a `StyleBox`, `src/ui/glass_pill_box.gd`)
draws a capsule or rounded rectangle with a glass gradient, a top highlight,
an optional fill gradient and an optional soft halo, and has the same
high-contrast and reduced-motion switches as `ChamferStyleBox`. `UiStyle`
gets `pill_box(kind, state)` and `calm_box()`; `button_box()` and
`panel_box()` return glass boxes. `ChamferStyleBox` stays for keycaps (they
are keys, not pills) and anything a phase has not reached yet.

**Glow**: `glow_color()` keeps its period and alpha range; every light
rises and falls over at least `LIGHT_EASE_MIN` = 0.5 s (new constant).
**Scanlines** go away (the landing page has grain, not scanlines);
`SCANLINE_*` is removed with the last screen that uses it.

## 11. Every mode

| | Normal | High contrast | Reduced motion | Colour-blind |
|---|---|---|---|---|
| Stage | tint, floor, vignette, grain | flat `bg.base` | still, no grain | as normal |
| Cells | glass | solid fill, wide edge | glass, still | as normal |
| Operator idle | black glass pill | solid pill, white edge | as normal | game's colour-blind operator colours |
| Operator lit | fill + aura | fill only, no aura | fill only, no aura motion | fill + aura |
| Particle | core, halo, trail | shape only, dense ring | halo off (today's rule), no trail | shapes and patterns as today |
| Particle since spec 15.33 | glass bead, halo, rings, droplets when Excited | flat shape, fill pattern, thick outline, core, dense ring, as before | bead, still; no halo, no rings; state letters | beads in the mode's colours, shape first |
| Observer | ring fills, halo when full | ring fills, no halo | ring fills at once | as normal |
| Reflection | shown where room | off | off | shown |
| Focus | ring + brighter fill + halo | yellow ring, no halo | ring + brighter fill, no halo | as normal |
| Entropy patterns | as today | as today (muted) | as today (still) | as today |

**Superseded 2026-11-24** in part (port design sections 5, 8 and 10): three
rows of this table are no longer true as written, and a fourth (*Operator
lit, reduced motion*) never was: under reduced motion there is no aura at
all, still or moving (`LookLevel.aura_shown()` is false at REDUCED), only
the lit fill. *Stage, reduced motion*:
still, and the grain stays visible but still (owner's answer 4), not "no
grain". *Stage, normal*: the grain steps 14 times a second only at the Full
graphics level; at Light it is still. *Reflection, normal and colour-blind*:
only at Full, in landscape, where there is room. The Graphics setting (Full
/ Light, Settings, Motion & time) adds a column the table does not show: at
Light the auras are texture quads (no aura shader), the grain is still, and
there is no reflection, no tint wash and no wave shader (the forward waves
are vertex bands). `LookLevel` (`src/ui/look/look_level.gd`) folds the
setting with reduced motion and high contrast into one level and holds the
whole table (port design section 8). The one red is the refused-move edge
(`board.refused`, section 7).

## 12. Testing, per phase

Every phase:

- `tests/unit/test_ui_style.gd`: every new token in `CONTRAST_PAIRS` where it
  is text or an edge; the ΔE and hue rules for every changed
  `CHROME_ACCENTS` token in every vision mode; `GlassPillBox` draws no glow,
  halo or grain in high contrast and under reduced motion; `LIGHT_EASE_MIN`.
- `screens/shots.gd` at 1280x720, `--size 960x540` and `--size 390x664`,
  each also with `--lang he` and `--touch`: every region "short by 0".
- The full unit suite, `verify_levels.gd`, `test_full_game.gd`,
  `i18n_extract.gd` (0 / 0 / 0) and `i18n_pseudo.gd` stay green.

Phase 1 adds:

- Unit tests for the pure parts: the lit curve of an operator (rise 0.5 s,
  fall 0.8 s, a second hit while lit never dips, never faster than
  `LIGHT_EASE_MIN` from 0 to full), the
  Observer fill, the reflection rule (shown / hidden by layout, mode and
  space).
- `test_board_smoke.gd`: on a level replay driven by `step()`, an operator
  hit by a particle is lit and shows its aura; in high contrast and under
  reduced motion no aura, halo, trail, reflection or grain node is visible;
  in the upright layout no reflection. The light budget: count of visible
  glow quads stays within the rule on the busiest level (level 25).
- Softened effects: no shake on the Overlord ending, no red in any board
  effect except the refused-move edge, and no effect whose alpha rises from 0 to full in less than
  `LIGHT_EASE_MIN` (checked on the effects' pure curves).
- `test_atmosphere_smoke.gd`: the stage shows on a level without entropy;
  the entropy patterns behave as today on one with entropy.
- `test_hud_layout_smoke.gd`: unchanged results (the look must not move the
  layout).
- A phone check by a human: the web build on one iPhone and one mid Android
  phone, level 25, replay at 60 fps or close. Recorded in the plan's notes.

Phase 2 adds: `test_hud_layout_smoke.gd`, `test_rewind_smoke.gd`,
`test_wave_timing_smoke.gd`, `test_touch_hints_smoke.gd` and the HUD shots at
the three sizes, with the calm backing under every HUD text checked by the
contrast pairs.

Phase 3 adds: `test_menus_smoke.gd`, `test_result_tabs_smoke.gd`,
`test_settings_tabs_smoke.gd`, `test_splash_smoke.gd`,
`test_language_smoke.gd`, `test_rotation_smoke.gd`, and every menu shot.

## 13. Left to the builder

- Exact gradient textures for the four auras (small, e.g. 128 px, made in
  code at startup or stored as PNGs under `assets/`), and the halo and trail
  sizes, inside the budget and the timing rules above.
- The exact token values, starting from the candidates, until the tests
  pass; recorded in visual style spec 3.1.
- How `GlassPillBox` draws its capsule (polygon with enough points to look
  round at 44 px and at font scale 2.0).
- Where the stage term lives in the backdrop shader, as long as the entropy
  patterns behave as today.
- Which existing tests need new expected values because a colour moved;
  the rules they check do not change.

## 14. Open

- **Paper later**: a "new day" change swaps the tokens of section 10; its own
  design comes with the story's Phase 5.
- **Phone budget**: if the human phone check misses 60 fps on level 25, the
  first thing to drop is the trail, then the reflection; the auras stay.
