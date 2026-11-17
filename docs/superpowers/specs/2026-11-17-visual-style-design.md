# The Operator Matrix: Visual Style Design

**Status: PROPOSAL — awaiting owner approval.** Nothing in this document is implemented. No code, scene or asset has been changed for it. When the owner approves a direction, this document becomes spec section 15.15 (visual style and tokens) and 15.16 (screen layouts) of `2026-05-14-operator-matrix-design.md`, and it replaces the sketch in 8.3.

Date: 2026-11-17. Inputs: the UI audit (48 headless screenshots at 1280×720 and 960×540, layout measurements, font and spacing counts), `src/ui/theme_palette.gd`, the Shell half of `src/main/main.gd`, `src/ui/hud.gd`, and spec sections 8, 14 and 15.

---

## 1. Intent

The owner asked to rethink the whole UI design, and to rethink it fully where no styling idea was written down. No styling idea is written down: section 8 has a colour table and an outdated layout sketch, and nothing else. The current look grew screen by screen. This proposal writes the idea down once, so every screen follows it.

The game is a calm, turn-based puzzle about steering chaos towards balance. The style must:

1. **Make the board the hero.** Particles, operators and the chaos backdrop carry the meaning. Everything else is quieter than they are.
2. **Read the same on every screen.** One set of colours, one type scale, one spacing grid, one way to draw a button, a panel and a focus ring.
3. **Stay accessible first.** Every text ≥ 4.5:1, every control edge ≥ 3:1, a focus ring you cannot miss, no meaning in colour alone, font scale 0.8–2.0 without breaking a screen, reduced motion that is truly still.
4. **Look right on the web.** Ship a real font, so the web build stops falling back to whatever `SystemFont` finds.
5. **Fit 1280×720 without page scrolling** at font scale 1.0. Only lists that can grow (mistakes, key bindings, levels) scroll, inside their own region.

### 1.1 What the audit found

| # | Finding | Effect |
|---|---|---|
| F1 | Two widget kits: `theme_palette.gd` (board, HUD) and the Shell kit in `main.gd` (menus). Each has its own button, panel, label and restyle code; the Shell reads some colours from the palette by method name and falls back to its own. | Buttons on the HUD and on the menus differ in padding (12/6 vs 16/10), radius (8 vs 8/10), border width, hover and disabled looks. Two places to change for every fix. |
| F2 | No font file. `ThemeDB.fallback_font` everywhere; keycaps use a bold monospace `SystemFont`. | On the web the system font list falls back, so letter shapes, widths and wrapping change per browser. Layouts measured on desktop overflow on the web. |
| F3 | Font sizes chosen per call: the audit counted 8 sizes in common use, and literal sizes in the code range over 12, 14, 15, 16, 18, 20, 22, 26, 28, 32, 45, 56 and 60 px (most common: 18, 14, 16, 20, 15). | No hierarchy; similar texts differ by 1–2 px. |
| F4 | Spec 8.3 sketch shows a bottom tray and a top title; the game has a right-hand HUD rail. | The spec no longer describes the game. |
| F5 | Settings screen is one column 2392 px tall at 1280×720. | About 3.3 screens of scrolling for 17 settings and 14 key bindings. |
| F6 | The fail result screen is 1282 px tall (mistakes, pattern you missed, breakdown, time). | The outcome, the score and the buttons are on screen, but the most useful part ("What went wrong") is cut after two rows. |
| F7 | HUD info block on level 25 is 472 px tall inside a 381 px scroll area (91 px short). "Next:" chips and "NEXT WAVE" show the same wave twice; the level name wraps to two lines; the status line takes 43 px. | The collectors scroll out of view on big levels. |
| F8 | Current text contrast failures: `GameTypes.COLOR_OVERLOAD` #dc2626 used as text on panel #11112b is 3.82:1; `muted` #6b7280 on panel is 3.81:1; empty star outline #4b4f7a is 2.31:1 (needs 3:1 as a graphic). | Fails WCAG 1.4.3 / 1.4.11. |
| F9 | Focus ring is white on the board kit, palette-white or mint on the Shell kit, yellow in high contrast. | Inconsistent focus look; on the accent-filled primary button a white ring sits on a pale fill (2.17:1). |
| F10 | Spec sections 15.15 and 15.16 do not exist (15.14 jumps to 15.17). | This document fills them. |

---

## 2. Three visual directions

All three keep the game's rules for meaning: particle shape + pattern + colour (14.3), operator tile colours (8.1), the chaos backdrop's three patterns (15.13), and high contrast as a separate, stronger mode (14.6). They differ in mood, surfaces, type and how loud the chrome is.

### 2.A "Night Instrument" (recommended)

**Mood words:** calm, precise, nocturnal, measured, quiet confidence. A lab instrument on a dark bench at night: the board glows a little, the panels are matte and recede.

This is an evolution of what already works (title screen, level cards, tutorial pictures), made consistent and given a real typeface.

**Palette (normal / high contrast)**

| Token | Normal | High contrast | Use |
|---|---|---|---|
| `bg.base` | #0a0a1a | #1a1a1a | Screen background (spec 8.1 / 14.6, unchanged) |
| `surface.panel` | #13142f | #000000 | Panels, HUD rail, dialogs |
| `surface.raised` | #1c1e44 | #0d0d0d | Buttons, rows, cards |
| `surface.hover` | #262a5c | #262626 | Hover / pressed fill |
| `surface.cell` | #0e0f26 | #0b0b0b | Empty grid cell |
| `text.primary` | #eceeff | #ffffff | Body text, labels |
| `text.secondary` | #a9aed6 | #e6e6e6 | Help text, captions |
| `accent` | #a3a9ff | #ffe14d | Selection, headings, links |
| `focus.ring` | #ffffff | #ffe14d | Keyboard focus |
| `status.danger` | #ff7a7a | #ff6b6b | Failure text, "cost the win" |
| `status.good` | #34d399 | #4ade80 | Success, Pulse, equilibrium |

Accent moves from #8aa2ff to #a3a9ff (a little more violet), so it no longer sits next to the blue particle (#3b82f6) and the order side of the gauge.

**Type:** **Atkinson Hyperlegible Next** (Braille Institute; SIL Open Font License 1.1; on Google Fonts) for all UI text. It was drawn for low-vision readers: open counters, distinct I / l / 1 and 0 / O. **Atkinson Hyperlegible Mono** (same family, same licence) for numbers, scores, timers, the `x5` / `d9` badges and keycaps. One family, two widths: they match without effort. Variable font, so one file per family covers Regular to Bold.

**Spacing:** 4 px base grid; 8 between related items, 16 between groups, 24 inside panels.

**Shapes:** panels radius 12, 1 px subtle border; buttons radius 8, 2 px border that is a real control edge (≥ 3:1); chips and keycaps radius 4; pills for wave pips. No drop shadows, no gradients on chrome. Depth comes from surface steps (panel → raised → hover).

**Board:** cells are flat `surface.cell` squares on a 1 px grid line, as now. Operators keep their filled rounded tiles with a white glyph and the facing chevron. Particles keep shape + pattern + colour + a lightened outline. Sources and collectors keep their coloured frames and rings. The chaos backdrop (15.13) stays exactly as specified: dim, still lattice for order, slow breathing rings for balance, drifting contours for chaos.

**Trade-offs.**
+ Lowest risk: same dark world, the screens that work keep working, the shader and particle code stay.
+ Best fit with the backdrop rule "a few percent of luminance": a dark base is what makes the backdrop readable without being loud.
+ The font is the strongest accessibility choice available under the OFL.
− Least surprising. It will look like a cleaned-up version of today, not a new game.
− Adds about 150–250 KB of font data to the web download (two variable files; to be measured).

### 2.B "Drafting Table"

**Mood words:** warm, analogue, studious, tactile, daylight. A puzzle drawn in ink on cream drafting paper, with blueprint-blue lines.

| Token | Normal | High contrast |
|---|---|---|
| `bg.base` | #ece4d2 (paper) | #ffffff |
| `surface.panel` | #f6f1e4 | #ffffff |
| `text.primary` | #0b0f1a (16.97:1 on panel) | #000000 |
| `text.secondary` | #5a5446 (6.67:1) | #000000 |
| `accent` | #2747c9 (6.58:1) | #0000c0 |
| `status.danger` | #b4231b (5.82:1) | #a00000 |

**Type:** **IBM Plex Sans** + **IBM Plex Mono** (OFL), a technical-drawing feel.
**Spacing:** 8 px base, generous margins, thin 1 px ink rules.
**Shapes:** square corners (radius 2), hairline borders, hatched fills for disabled states.
**Board:** the grid is printed blueprint lines; operators are ink stamps; particles would be drawn as darker, saturated ink; the chaos backdrop would become pencil hatching (order: ruled lines; chaos: scribbles).

**Trade-offs.**
+ Distinctive and calm; strong identity.
− The particle and operator colours fail on paper: yellow #eab308 is 1.70:1, green #22c55e 2.02:1, red #ef4444 3.34:1 on #f6f1e4. Spec 8.1 and the colour-blind table 14.3 would need a whole new, darker set, and every tutorial picture would change.
− The chaos backdrop shader is built for luminance added to a dark base; it needs a rewrite.
− High contrast becomes a light mode, which the current 14.6 ruling does not describe.
− A bright screen in a dark room; most web puzzle players expect a dark game.

### 2.C "Synth Console"

**Mood words:** electric, nocturnal, rhythmic, arcade, alive. A modular synthesizer: near-black panels, neon traces, glowing signals that pulse with the music.

| Token | Normal | High contrast |
|---|---|---|
| `bg.base` | #05060a | #000000 |
| `surface.panel` | #0d0f17 | #000000 |
| `text.primary` | #f2f2f2 (17.09:1) | #ffffff |
| `text.secondary` | #8b93b8 (6.34:1) | #e6e6e6 |
| `accent` | #00e5ff (12.44:1) | #ffe14d |
| `accent.hot` | #ff2e88 (5.46:1) | #ff6b6b |

**Type:** **Space Grotesk** (OFL) for headings and UI, **JetBrains Mono** (OFL) for numbers.
**Spacing:** 4 px base, tight; thin 1 px neon outlines.
**Shapes:** chamfered corners (cut 45°) on panels and buttons, LED-style pips.
**Board:** cells as dark sockets, grid lines faint cyan, operators as lit modules with a soft bloom, particles with a glow trail, backdrop with scanline grain.

**Trade-offs.**
+ Exciting; ties into the synthesised music (spec 9, 15.13) well.
− Neon cyan accent collides with the Subtractor (#06b6d4) and hot pink with the Multiplier (#ec4899): the chrome would compete with the board.
− Glow, bloom and trails fight reduced motion and the "never flashes" rule, and the GL Compatibility renderer on the web makes glow costly.
− Chamfered StyleBoxes need custom drawing; Godot's `StyleBoxFlat` only does round corners (it can fake a chamfer with `corner_detail = 1`, which looks rough at small sizes).
− The busiest of the three, against intent 1 ("the board is the hero").

### 2.D Recommendation

**Direction A, "Night Instrument".** It meets every constraint with the least churn, keeps everything the owner wants kept, fixes the real problems (two kits, no font, no scale, overflowing screens) and gives the game a written, consistent style. B and C are worth having seen, but each needs the board colours or the backdrop rethought, which is a far larger change than a UI pass. Ideas worth borrowing: B's hatched disabled state (a pattern, not just a dim colour) and C's LED-style wave pips (already close to what exists).

---

## 3. Token system (recommended direction)

One script replaces both kits: **`src/ui/ui_style.gd`** (proposed name; pure static, reads `SettingsManager` like `theme_palette.gd` does today). It builds one Godot **`Theme`** in code, with type variations, and Main assigns it to the root, so every `Control` inherits fonts, sizes, StyleBoxes and colours without per-node overrides. After a settings change it rebuilds the Theme once; `restyle_tree()` / `style_tree()` and their metadata go away. Custom-drawn controls (board, gauge, keycaps, stars, pictograms) read token values from the same script.

Token names are `group.name`. Values are logical pixels at the 1280×720 base size and font scale 1.0.

### 3.1 Colour

| Token | Normal | High contrast | Replaces |
|---|---|---|---|
| `bg.base` | #0a0a1a | #1a1a1a | `ThemePalette.background()`, `Shell.color(&"background")` |
| `bg.grid` | #1a1a3a | #3a3a6a | menu background grid, `grid_line()` |
| `surface.panel` | #13142f | #000000 | `panel()` #11112b, Shell `panel` #10102a |
| `surface.raised` | #1c1e44 | #0d0d0d | Shell `panel_raised`, button base #191938 |
| `surface.hover` | #262a5c | #262626 | Shell `panel_hover`, button hover lerp |
| `surface.cell` | #0e0f26 | #0b0b0b | `cell_fill()` |
| `surface.wall` | #2a2a4e | #6a6a6a | `wall()` |
| `line.subtle` | #2a2d5c | #3a3a6a | `panel_border()`, decorative only |
| `line.control` | #6b70a8 | #ffffff | button / input / row edges (must be ≥ 3:1) |
| `line.grid` | #1a1a3a | #3a3a6a | `grid_line()`; width 1 / 2 |
| `line.board` | #2c2c5a | #ffffff | `cell_border()` |
| `text.primary` | #eceeff | #ffffff | `text()` |
| `text.secondary` | #a9aed6 | #e6e6e6 | `text_dim()`, Shell `muted` |
| `text.disabled` | #7c82b0 | #9a9a9a | disabled buttons (exempt, kept ≥ 4.5 anyway) |
| `accent` | #a3a9ff | #ffe14d | `accent()`, section headings, selected state |
| `on.accent` | #0a0a1a | #000000 | text on accent fill |
| `action.primary` | #a3a9ff | #ffffff | primary button fill |
| `on.primary` | #0a0a1a | #000000 | text on the primary button |
| `action.pulse` | #34d399 | #4ade80 | Pulse button edge and tint |
| `focus.ring` | #ffffff | #ffe14d | every focus ring, the board cell cursor |
| `focus.gap` | #0a0a1a | #000000 | 2 px gap between ring and a filled control |
| `status.good` | #34d399 | #4ade80 | `good()`, equilibrium |
| `status.danger` | #ff7a7a | #ff6b6b | danger **text** and outlines |
| `status.danger.fill` | #dc2626 | #ff5a5a | flashes and fills only, never text |
| `status.warn` | #fbbf24 | #ffd166 | countdown last 10 s, warnings |
| `status.stasis` | #9ca3af | #d1d5db | stasis (was #6b7280, failed as text) |
| `gauge.chaos` | #ef4444 | #ff5a5a | gauge bar |
| `gauge.chaos.text` | #ff8a8a | #ff6b6b | "CHAOS 32%" label |
| `gauge.order` | #3b82f6 | #5aa0ff | gauge bar |
| `gauge.order.text` | #7aa7ff | #5aa0ff | "ORDER 68%" label |
| `star.fill` | #eab308 | #ffd60a | earned star |
| `star.empty` | #7c82b0 | #ffffff | unearned star outline (was #4b4f7a, 2.31:1) |
| `op.adder` … `op.divider` | spec 8.1 | spec 8.1 | unchanged |
| `particle.*` | spec 14.3 per colour-blind mode | same | unchanged |

### 3.2 Type

Fonts (to be added as `assets/fonts/`, not downloaded yet):

- `font.ui` — Atkinson Hyperlegible Next, variable (weights 400 Regular, 700 Bold used).
- `font.mono` — Atkinson Hyperlegible Mono, variable (400, 700). Tabular by design.

Godot: `FontFile` with `FontVariation` resources for weight; MSDF off (sizes are fixed steps); hinting light; subpixel positioning auto. The keycap face becomes `font.mono` Bold, so desktop and web match and the `SystemFont` fallback in `keycap.gd` is no longer needed.

Type scale (6 steps replace the current ad-hoc sizes):

| Token | Size / line height | Weight | Use | Replaces |
|---|---|---|---|---|
| `type.caption` | 14 / 20 | 700, +4% tracking | section titles in the HUD, small print, "Best 1,030" | 12, 14, 15 |
| `type.body` | 16 / 24 | 400 | help text, mistake details, status line | 14, 16 |
| `type.label` | 18 / 24 | 700 | buttons, row titles, card titles | 15, 18, 20 |
| `type.heading` | 22 / 28 | 700 | section headings, HUD level name, score | 20, 22, 26 |
| `type.title` | 32 / 40 | 700 | screen titles ("Settings"), result outcome on wins | 28, 32 |
| `type.display` | 52 / 60 | 700 | game name on the title screen, "Overload" / "Level complete" | 45, 56, 60 |
| `type.num.*` | same steps in `font.mono` | 400 / 700 | score, timers, counts, `x5`, keycaps | — |

Rules: every size is `token × font_scale`, rounded; nothing under 12 px at scale 0.8 (caption floor). All-caps section titles become sentence case in `type.caption` Bold; caps made letters harder to read for some low-vision players and doubled with the screen reader reading them letter by letter on some engines. Text inside grid cells (densities, `S1`, `C2`, `0/40`) keeps `fitted_font_size()` but uses `font.mono`.

### 3.3 Spacing, size, shape

| Token | Value | Use |
|---|---|---|
| `space.1` | 4 | inside chips, icon to text |
| `space.2` | 8 | between related items, button row gaps |
| `space.3` | 12 | button horizontal padding |
| `space.4` | 16 | between groups, panel padding in the HUD |
| `space.6` | 24 | panel padding on menus and results |
| `space.8` | 32 | screen margin |
| `space.12` | 48 | gap above the title-screen menu |
| `size.target` | 44 | minimum side of anything pressable (unchanged) |
| `size.button` | 44 | standard button height |
| `size.button.primary` | 56 | Pulse, Continue, Retry / Next level |
| `size.rail` | 392 | HUD rail width at scale 1.0 (grows with scale up to 480, then wraps) |
| `size.content.max` | 960 | widest reading column on menus |
| `radius.s` | 4 | chips, keycaps, pips |
| `radius.m` | 8 | buttons, rows, operator tiles |
| `radius.l` | 12 | panels, level cards, dialogs |
| `border.subtle` | 1 (HC 2) | decorative panel border |
| `border.control` | 2 (HC 2) | button, input, row edge |
| `border.focus` | 3 (HC 4) | focus ring width; drawn outside the control (expand 3) with a 2 px `focus.gap` |
| `motion.fast` | 0.12 s | hover, focus, press |
| `motion.base` | 0.18 s | screen fade (`FADE_SEC`), panel open |
| `motion.slow` | 0.32 s | star reveal step, banners |
| `motion.ease` | ease-out cubic | all UI tweens |

### 3.4 Widget variations (Theme type variations)

| Variation | Base | Look |
|---|---|---|
| `Button` | Button | `surface.raised`, 2 px `line.control`, radius 8, padding 12/8, `type.label`; hover `surface.hover` + `accent` edge; pressed `surface.hover` 25 % toward accent; disabled `surface.panel`, 2 px hatched edge at 50 %, `text.disabled` |
| `ButtonPrimary` | Button | fill `action.primary`, text `on.primary`, height 56, ring keeps the 2 px gap |
| `ButtonPulse` | Button | `surface.raised`, 2 px `action.pulse` edge, 12 % pulse tint, height 56, keycap on the right |
| `ButtonDanger` | Button | like Button, edge and text `status.danger` |
| `ButtonQuiet` | Button | no fill, no edge until hover/focus (toggles, inline links) |
| `Card` | Button | level card: `surface.raised`, radius 12, 1 px `line.subtle`, 2 px `line.control` on hover; locked: `surface.panel`, `text.secondary`, lock pictogram |
| `Panel` | PanelContainer | `surface.panel`, radius 12, 1 px `line.subtle`, padding 24 |
| `PanelRail` | PanelContainer | as Panel, padding 16 (HUD) |
| `Row` | PanelContainer | `surface.raised`, radius 8, 1 px `line.subtle`; focused: 3 px `focus.ring` |
| `Chip` | PanelContainer | radius 4, 1 px coloured edge, padding 4/8 (wave chips, "Next:") |
| `Caption`, `Body`, `Heading`, `Title`, `Display` | Label | the type steps |
| `Numeric` | Label | `font.mono` |

---

## 4. Screen layouts at 1280×720

All sketches are to scale in spirit: one character ≈ 10 px across, one line ≈ 24 px down. Sizes are at font scale 1.0. The window keeps `canvas_items` stretch with the 1280×720 base, as now.

### 4.1 Title screen (kept; tokens and font only)

```
+--------------------------------------------------------------------------------+
|  bg.base + bg.grid lines + drifting particle shapes (still with reduced motion)|
|                                                                                |
|                 +--------------------------------------------+   Panel 688 w   |
|                 |            [+] [-] [*] [/]   operator tiles |   radius 12     |
|                 |                                            |                 |
|                 |          The Operator Matrix               |   type.display  |
|                 |  Place operators, send the pulse, and      |   type.body,    |
|                 |  steer chaos into equilibrium.             |   text.secondary|
|                 |        +==========================+        |                 |
|                 |        |   Continue: Level 10     |        |   ButtonPrimary |
|                 |        +==========================+        |   360 x 56      |
|                 |        |   Level select           |        |   Button 360x44 |
|                 |        |   Settings               |        |   gap 8         |
|                 |        |   Quit                  |        |                 |
|                 |              * 23 of 75 stars             |   type.num.label|
|                 |   Move [Up][Down] or [W][S]  Select [Enter]|   keycaps       |
|                 +--------------------------------------------+                 |
+--------------------------------------------------------------------------------+
```

Changes: "Level Select" becomes sentence case "Level select" (matches the result screen). The key help line uses keycaps (it is plain text today). Total panel height 528, centred.

### 4.2 Level select (kept; spacing and focus fixed)

```
+--------------------------------------------------------------------------------+
| [Back]  Level select                                        *  23 of 75 stars  |  header 72
|--------------------------------------------------------------------------------|
|  World 1: Accumulation                                          14 of 15 stars |  type.heading accent
|  +------------+ +------------+ +------------+ +------------+ +------------+  ^ |
|  | 1          | | 2          | | 3          | | 4          | | 5          |  | |  Card 224 x 96
|  | First Pulse| | Crossed... | | Meeting... | | Two Gaps   | | Critical...|  | |  gap 12
|  | ***  360   | | ***  410   | | ***  450   | | ***  520   | | **o 1,030  |  | |
|  +------------+ +------------+ +------------+ +------------+ +------------+  | |
|  World 2: Resolution                                             9 of 15 stars | |  scroll region
|  +------------+ ... five cards ...                                           | | |  (follows focus)
|  World 3: Multiplication                                          locked       | |
|  +------------+  locked: lock pictogram, text.secondary, no stars           v  |
|--------------------------------------------------------------------------------|
| Level 10: Balance Act. 0 of 3 stars. Not played yet.                           |  status 32
+--------------------------------------------------------------------------------+
```

Changes: one card size (224×96) and 12 px gaps; the focused card gets the standard 3 px ring outside the card (today it is a white corner bracket that reads like the board cursor); locked cards show a lock pictogram instead of the word "Locked" in the corner (the word stays in the accessible name); 5 worlds × 136 = 680 px scroll region, so worlds 4–5 scroll, as now.

### 4.3 Game board + HUD (restructured rail)

```
+------------------------------------------------------+-------------------------+
|                                                      | Lv 25  The Operator ... | heading, 1 line,
|  chaos backdrop (behind everything, 15.13)           |              Turn 1/3   | ellipsis   32
|                                                      | Score 0         o o o   | num.heading 28
|   +----------------------------------------------+   |-------------------------|
|   |                                              |   | Wave 1 of 3   (=)( )( ) | wave block 64
|   |                                              |   | Next  [o x1 S1>] [# x5 S2v]| (merged: no
|   |                                              |   |-------------------------|  second list)
|   |             grid, cell <= 54 px              |   | Chaos 32%     Order 68% | gauge 88
|   |             (12 x 12 = 648 px)               |   | [####|....<>..|=====]   |
|   |                                              |   | zone 48-52  next 39%  ->more chaos
|   |                                              |   |-------------------------|
|   |                                              |   | Collectors              | 20 + 28/row
|   |                                              |   |  C1 o  [#######-----] 22/40
|   |                                              |   |  C2 #  [###---------]  3/8
|   +----------------------------------------------+   |   ... scrolls if > 4    |
|  > Pick an operator (keys 1 to 4), place it ...      |=========================|
|    status strip, type.body, 1 line + ellipsis 40     | [1 +x2][2 -x0][3 *x0][4 /x0]  tray 66
|                                                      | [ Rotate (R)][Remove (X)]| 44
|                                                      | (stopwatch) Planning 0:01 | 24
|                                                      | [====== Pulse   (P) ====]| 56
|                                                      | [Hint H][Restart][Menu][Settings] 44
+------------------------------------------------------+-------------------------+
 x 0                                               872 880                    1272
```

Rail: x 880–1272 (392 wide), y 8–712, padding 16. Two regions:

- **Info** (top, scrolls only when it must): level line 32, score 28, wave block 64, gauge 88 (hidden without entropy), collectors 20 + 28 per row. With three collectors and 8/16 px gaps it is 32+8+28+16+64+16+88+16+104 = 372 px.
- **Controls** (bottom, never scrolls): tray 66, edit row 44, timer 24, Pulse 56, button row 44, gaps 8 → 266 px, plus a 16 px group gap.

Available: 704 − 32 padding = 672. Info gets 672 − 266 − 16 = 390 ≥ 372. **Level 25 and level 5 fit without scrolling** at scale 1.0 (today level 25 is 91 px short).

How the 91+ px are found:

1. The "NEXT WAVE" section (title 17 + chips 32 + gap 8 = 57 px) is merged into the wave block: the "Next:" chips gain the source label and direction arrow that only the second list had (`[o x1 S1 >]`). One list, not two.
2. The status line (43 px) leaves the rail and becomes a **status strip** under the board (40 px, one line, ellipsis; the full text stays in the live region and in the strip's tooltip). The grid's cell size is capped so the grid plus strip fit: 12 rows × 54 = 648 + 40 + margins ≤ 720.
3. The level name is one line with ellipsis (the full name is in the accessible name and tooltip); "Level 25" shortens to "Lv 25" only when the name would otherwise not fit. Saves 31 px on long names.
4. The gauge is 88 px instead of 115: the advice ("→ more chaos") moves onto the same row as "zone 48–52" and "next 39%".
5. The "OPERATORS" title (17 px) goes: the tray tiles already carry their key number and name.

At font scale 1.5–2.0 the rail widens to 480 px, the board shrinks to fit, the info region scrolls (with the focused item kept in view, as now), and the controls region wraps buttons into two rows (`HFlowContainer`, as now). The tutorial overlay (15.10) keeps its current place left of the rail.

### 4.4 Result screen: win

Two columns inside one panel 1184×656 (margin 48 left/right, 32 top/bottom).

```
+--------------------------------------------------------------------------------+
| +----------------------------------------------------------------------------+ |
| |  LEFT 400                          | RIGHT 720 (own scroll region)          | |
| |                                    |                                       | |
| |   Level complete     type.display  |  No mistakes.          type.heading   | |
| |   Level 1: First Pulse  secondary  |                                       | |
| |                                    |  Breakdown                            | |
| |      *     *     *   (star 56)     |   Turns played           3 of 3       | |
| |                                    |   Score per turn   110 + 120 + 140    | |
| |   Score 370          num.title     |   Particles collected          4      | |
| |   Best 370. Your best run.         |   Particles lost               0      | |
| |   Top rating: 3 of 3 stars.        |   Perfect turns    3 (+100 each)     | |
| |                                    |   Density delivered       7 of 5      | |
| |  +==============================+  |                                       | |
| |  |        Next level            |  |  Time                                 | |
| |  +==============================+  |   Wave 1   0:12 + 0:04 = 0:16         | |
| |  [ Retry         ][ Level select ] |   Wave 2   0:09 + 0:05 = 0:14         | |
| |                                    |   Total    0:46                       | |
| +----------------------------------------------------------------------------+ |
+--------------------------------------------------------------------------------+
```

Left column total: 60 + 28 + 16 + 56 + 16 + 40 + 24 + 24 + 32 + 56 + 8 + 44 = 404 px; it never scrolls and the buttons never move. Right column: up to 592 px visible; a 3-star win (6 breakdown rows + up to 8 time rows) is about 520 px.

### 4.5 Result screen: fail (and wins below 3 stars)

```
+--------------------------------------------------------------------------------+
| +----------------------------------------------------------------------------+ |
| |  LEFT 400                          | RIGHT 720 (scrolls)                    | |
| |                                    |  What went wrong       type.heading   | |
| |   Overload        display, danger  |  No stars: the mistakes that cost the | |
| |   Level 8: Wave Collapse           |  win come first.                      | |
| |   Chaos took over the grid, so the |  +----------------------------------+ | |
| |   level ended early.     body      |  |/!\ Turn 2 - Overload - Cost the win| | |
| |                                    |  |    Try: lose fewer particles ...   | | |
| |      o     o     o                 |  +----------------------------------+ | |
| |   Score 0     Best 1,440           |  |(v) Turns 1-2 - No perfect turn ~200| | |
| |                                    |  |    Try: a turn with one collect...| | |
| |  +==============================+  |  +----------------------------------+ | |
| |  |          Retry               |  |  ... up to 6 rows, 64 px each       | | |
| |  +==============================+  |  And 2 more smaller mistakes.         | | |
| |  [ Retry and show my mistakes  ]   |                                       | |
| |  [ Level select                ]   |  Pattern you missed                   | |
| |                                    |  [+] > [-]  About 2,370 more points   | |
| |                                    |                                       | |
| |                                    |  [ Details: breakdown and time  v ]   | |
| +----------------------------------------------------------------------------+ |
+--------------------------------------------------------------------------------+
```

Rules:

- A mistake row is **two lines when not focused**: the heading and the "Try:" line (64 px). The "what happened" sentence shows when the row has focus or is hovered, and is always in the row's accessible description and in the announcement, so nothing is lost for screen readers. Six closed rows = 6 × 64 + 5 × 8 = 424 px.
- Breakdown and Time move behind a **Details** disclosure button (closed by default on a fail, open by default on a win). Opening it scrolls the right column to it.
- Right column at scale 1.0, fail with 6 mistakes: 28 + 48 + 424 + 24 + 16 + 80 + 16 + 44 = 680. That is 88 px more than the 592 visible, so the right column scrolls a little in the worst case, inside its own region; the outcome, score and buttons on the left never move. Typical fails (≤ 4 mistakes) fit without scrolling. **Page height drops from 1282 px to 656 px.**
- Focus order: Retry (initial focus) → Retry and show my mistakes → Level select → mistake rows → Pattern → Details. Move up/down as 15.11 describes, now within the right column.

### 4.6 Settings (two panes)

```
+--------------------------------------------------------------------------------+
| [Back]  Settings                                                               |  header 72
|--------------------------------------------------------------------------------|
|  +------------------+  +------------------------------------------------------+ |
|  | > Display        |  | High contrast                               [ Off  o]| |  Row 64
|  |   Motion & time  |  | Stronger borders, plain background, white text.     | |
|  |   Sound          |  |------------------------------------------------------| |
|  |   Screen reader  |  | Font scale                     [====o--------] 100% | |
|  |   Controls       |  | Text size, from 80 to 200 percent.                  | |
|  |   Progress       |  |------------------------------------------------------| |
|  |                  |  | Colour-blind mode     o # ^ <>    [ Off          v] | |
|  |                  |  | Particles also always differ by shape.              | |
|  |                  |  |------------------------------------------------------| |
|  |  nav 240 w       |  | Preview: a tile, a particle, a button and body text  | |
|  |  Button rows 48  |  |  drawn with the current settings            (128)   | |
|  +------------------+  +------------------------------------------------------+ |
|                         content pane 880 w, max 560 tall, scrolls if needed    |
|--------------------------------------------------------------------------------|
| [Up][Down] move  [Left][Right] change  [Enter] toggle  [Esc] back              |  footer 40, 1 line
+--------------------------------------------------------------------------------+
```

Categories and their rows (from today's 17 rows + 14 key rows):

| Category | Rows | Height at 1.0 |
|---|---|---|
| Display | High contrast, Font scale, Colour-blind mode, live preview | 3 × 72 + 128 = 344 |
| Motion & time | Reduced motion, Auto-pulse timer | 2 × 72 = 144 |
| Sound | Mute, Sound effects volume, Music volume | 216 |
| Screen reader | Screen-reader announcements, Show announcements as text | 144 |
| Controls | one row per action (48 px each, 14 actions) + Reset all controls | 14 × 48 + 56 = 728 (scrolls inside the pane) |
| Progress | Reset progress (danger button, confirm step) | 72 |

Every pane except Controls fits in 560 px at scale 1.0. Help texts are cut to one line at scale 1.0 (the Auto-pulse timer help is three lines today; its full text stays in the accessible description). The footer is one line of keycaps instead of two. **Tallest scrolling region: 728 px (Controls) instead of a 2392 px page.**

Navigation: the category list is a vertical list; Right or Enter moves into the pane, Left or Back returns to the list; Escape in the list leaves Settings. Opening Settings from the board opens Display. The selected category is remembered per session. The screen reader hears "Display, 1 of 6, category" and, on entering, the first row.

### 4.7 Overlays that stay as they are

The tutorial overlay (15.10), the hint chip and overlay (15.17), the replay banner, the end banner and the pause menu keep their layout; they take the new tokens and font only.

---

## 5. Accessibility constraints

### 5.1 Contrast (WCAG 2.2, computed with the WCAG relative-luminance formula)

Text needs 4.5:1 (3:1 for 24 px+ or 19 px Bold; we hold all text to 4.5). Control edges, focus rings, gauge bars and star outlines need 3:1 against what is next to them.

**Normal mode**

| Foreground | Background | Ratio | Need |
|---|---|---|---|
| `text.primary` #eceeff | `bg.base` #0a0a1a | 17.03 | 4.5 |
| `text.primary` #eceeff | `surface.panel` #13142f | 15.61 | 4.5 |
| `text.primary` #eceeff | `surface.raised` #1c1e44 | 13.83 | 4.5 |
| `text.primary` #eceeff | `surface.hover` #262a5c | 11.63 | 4.5 |
| `text.primary` #eceeff | `surface.cell` #0e0f26 | 16.36 | 4.5 |
| `text.secondary` #a9aed6 | `surface.panel` | 8.31 | 4.5 |
| `text.secondary` #a9aed6 | `surface.raised` | 7.37 | 4.5 |
| `text.secondary` #a9aed6 | `surface.hover` | 6.19 | 4.5 |
| `text.disabled` #7c82b0 | `surface.panel` | 4.86 | exempt (kept ≥ 4.5) |
| `text.disabled` #7c82b0 | `surface.raised` | 4.31 | exempt |
| `accent` #a3a9ff | `surface.panel` | 8.28 | 4.5 |
| `accent` #a3a9ff | `surface.raised` | 7.34 | 4.5 |
| `on.primary` #0a0a1a | `action.primary` #a3a9ff | 9.03 | 4.5 |
| `status.good` #34d399 | `surface.panel` | 9.35 | 4.5 |
| `status.danger` #ff7a7a | `surface.panel` | 7.12 | 4.5 |
| `status.danger` #ff7a7a | `surface.raised` | 6.31 | 4.5 |
| `status.warn` #fbbf24 | `surface.panel` | 10.76 | 4.5 |
| `gauge.chaos.text` #ff8a8a | `surface.panel` | 7.92 | 4.5 |
| `gauge.order.text` #7aa7ff | `surface.panel` | 7.53 | 4.5 |
| `gauge.chaos` #ef4444 (bar) | `surface.panel` | 4.77 | 3 |
| `gauge.order` #3b82f6 (bar) | `surface.panel` | 4.89 | 3 |
| `line.control` #6b70a8 | `surface.panel` | 3.86 | 3 |
| `line.control` #6b70a8 | `bg.base` | 4.21 | 3 |
| `focus.ring` #ffffff | `surface.panel` | 17.97 | 3 |
| `focus.ring` #ffffff | `surface.raised` | 15.93 | 3 |
| `star.fill` #eab308 | `surface.panel` | 9.37 | 3 |
| `star.empty` #7c82b0 | `surface.panel` | 4.86 | 3 |
| board cursor #ffffff | `surface.cell` | 18.83 | 3 |
| `op.adder` #f59e0b | `surface.cell` | 8.77 | 3 |
| `op.subtractor` #06b6d4 | `surface.cell` | 7.76 | 3 |
| `op.multiplier` #ec4899 | `surface.cell` | 5.34 | 3 |
| `op.divider` #10b981 | `surface.cell` | 7.42 | 3 |
| particle red #ef4444 | `surface.cell` | 5.00 | 3 |
| particle blue #3b82f6 | `surface.cell` | 5.12 | 3 |
| particle green #22c55e | `surface.cell` | 8.27 | 3 |
| particle yellow #eab308 | `surface.cell` | 9.82 | 3 |

Decorative lines (`line.subtle` #2a2d5c on panel, grid lines) are below 3:1 on purpose: they do not identify a control, and every control has a `line.control` edge or a fill that does. The focus ring on the primary button sits outside it with a 2 px `focus.gap`, so the ring is measured against the panel (17.97), not against the pale fill (2.17 today, F9).

**High contrast mode**

| Foreground | Background | Ratio |
|---|---|---|
| `text.primary` #ffffff | `surface.panel` #000000 | 21.00 |
| `text.primary` #ffffff | `bg.base` #1a1a1a | 17.40 |
| `text.primary` #ffffff | `surface.hover` #262626 | 15.13 |
| `text.secondary` #e6e6e6 | `surface.panel` #000000 | 16.83 |
| `text.secondary` #e6e6e6 | `surface.raised` #0d0d0d | 15.57 |
| `text.disabled` #9a9a9a | #000000 | 7.46 |
| `accent` #ffe14d | #000000 | 16.13 |
| `on.accent` #000000 | `accent` #ffe14d | 16.13 |
| `on.primary` #000000 | `action.primary` #ffffff | 21.00 |
| `focus.ring` #ffe14d | `bg.base` #1a1a1a | 13.37 |
| `focus.ring` #ffe14d | `surface.cell` #0b0b0b | 15.12 |
| `status.danger` #ff6b6b | #000000 | 7.57 |
| `status.good` #4ade80 | #000000 | 12.05 |
| `status.warn` #ffd166 | #000000 | 14.56 |
| `gauge.chaos` #ff5a5a | #000000 | 6.86 |
| `gauge.order` #5aa0ff | #000000 | 7.91 |
| `star.fill` #ffd60a | #000000 | 14.88 |
| `line.control` #ffffff | #000000 | 21.00 |

In high contrast the primary button becomes white with black text, so it differs from the yellow focus ring (today both are yellow and the Shell swaps the ring colour as a special case).

**Found by the audit and fixed by these tokens:** `COLOR_OVERLOAD` #dc2626 as text on panel 3.82 → `status.danger` #ff7a7a 7.12; `muted` #6b7280 as text 3.81 → `status.stasis` #9ca3af / `text.secondary`; empty star #4b4f7a 2.31 → #7c82b0 4.86.

### 5.2 Focus ring

One ring everywhere: `border.focus` 3 px (4 in high contrast), drawn **outside** the control with `expand_margin` 3, corner radius = control radius + 3, colour `focus.ring`, and a 2 px `focus.gap` ring between it and filled controls. The grid's cell cursor uses the same colour and width (corner brackets stay, since they also show the cursor on a cell that is itself framed). Focus is never shown by colour change alone. Focus moves never animate (no sliding ring), so reduced motion needs no special case.

### 5.3 Reduced motion

- Screen fades (`motion.base`) become instant cuts.
- Hover/press tweens become instant state changes.
- Star reveal: all earned stars appear at once, no overshoot.
- Title-screen drifting particles: still.
- Chaos backdrop, tutorial, hints, pulse timer: as 15.13, 15.10, 15.17, 15.14 already rule (still image, still caption, still glow, stepped bar).
- Nothing in this proposal adds motion that is not listed here.

### 5.4 Font scale 0.8–2.0

- Every type token scales; the caption floor is 12 px.
- Layouts must hold at 0.8, 1.0, 1.5 and 2.0 at 1280×720 with **no clipped text and no page-level horizontal scroll**. Vertical scroll is allowed only in the regions named in section 4 (level grid, HUD info, result right column, settings pane, Controls list).
- The HUD rail grows from 392 to at most 480 px; above that its buttons wrap.
- Buttons grow in height with text (min 44); rows wrap help text instead of eliding it at scale > 1.0.
- Verification: the screenshot script from the audit (`screens/shots.gd`) is extended to run every screen at 0.8 / 1.0 / 1.5 / 2.0 in both contrast modes, plus the layout measurer, which must report "short by 0" for every fixed region.

### 5.5 Other rules kept

44 px touch targets; shape + pattern before colour (14.3); keycaps for every key name (CLAUDE.md "Show a key on screen as a keycap"); accessible names and descriptions on every control (14.2); the game runs with godot-aria missing.

---

## 6. What is explicitly NOT changing

- **Title screen** composition, the operator tile row and the drifting background particles.
- **Level select** card grid, its world headings and the bottom status line.
- **Tutorial pictures** (15.10): the demo stage, caption emphasis with picture + underline, step pips.
- **Particle shapes and patterns** (circle solid, square hatch, triangle dots, diamond stripes) and the particle colours of every colour-blind mode (14.3).
- **Operator tile colours** (8.1) and glyphs, the facing chevron, source and collector frames.
- **High contrast mode** as a whole: black panels, white borders, yellow focus, 2 px lines (14.6). Only the primary button fill (white instead of yellow) and the tokens' naming change.
- **Chaos backdrop** shader, its three patterns, dimness and timing (15.13); the gauge's meaning and markers.
- **Music, sound, reverb** (9, 15.13).
- **Keyboard model**, key bindings, focus order between grid, tray and HUD (15.9).
- **Screen ids and navigation** (`main.gd`), the board/simulation split, every game rule.
- **The 1280×720 base size** and `canvas_items` stretch.

---

## 7. Implementation outline (for after approval; not started)

1. Add the two font files under `assets/fonts/` with their `OFL.txt`; check the licence text in the downloaded archive.
2. Write `src/ui/ui_style.gd` (tokens + Theme builder) with unit tests for every contrast pair in 5.1 (a test computes the ratios, so a future colour change cannot silently fail).
3. Assign the Theme at Main; port the Shell kit and `theme_palette.gd` callers to type variations; delete `restyle_tree()` / `style_tree()` metadata once nothing uses them. Keep `theme_palette.gd`'s board-drawing helpers (`draw_text_centered`, arrows, particle drawing) or move them to `src/ui/board_draw.gd`.
4. Re-lay the HUD (4.3), result screen (4.4–4.5) and settings (4.6).
5. Update spec 8.1 (point to tokens), replace 8.3, add 15.15 / 15.16 from this document; update CLAUDE.md "One palette".
6. Run all tests, `verify_levels.gd`, the smoke tests and the extended screenshot sweep.

---

## 8. Open questions for the owner

1. **Direction:** approve A "Night Instrument", or prefer B or C (or a mix: A with C's LED pips, A with B's hatched disabled state)?
2. **Font:** Atkinson Hyperlegible Next + Mono, or another OFL family (Inter + JetBrains Mono, IBM Plex Sans + Mono, Lexend)? Is ~150–250 KB more web download acceptable?
3. **Accent colour:** shift from #8aa2ff to #a3a9ff (more violet, further from the blue particle), or keep today's?
4. **High-contrast primary button:** white fill with black text (proposed), or keep yellow and keep the ring-swap special case?
5. **Status strip under the board:** acceptable that the grid shrinks from 57 to 54 px cells on 12×12 levels to make room, or should the status stay in the rail (and the rail scroll on the largest levels)?
6. **Result screen:** two columns with mistake details on focus (proposed), or keep one column with collapsible sections?
7. **Settings:** two panes with six categories (proposed), or one column with collapsible sections?
8. **HUD buttons:** keep Menu and Settings as two buttons, or merge them into one "Pause" button that opens a menu with Settings in it (saves one button)?
9. **Section titles:** drop the all-caps HUD section titles for sentence case (proposed)?
10. **Light theme:** is a light mode wanted at all, now or later? (Direction B is the only route to one, and it is costly.)
11. **Smaller screens:** should 960×540 (the audit's second size, phones in landscape) get its own compact layout rules in 15.16, or is 1280×720 with stretch enough?
