# The Operator Matrix: Visual Style Design

**Status: APPROVED 2026-11-17: direction C "Synth Console".** The owner chose direction C, Space Grotesk + JetBrains Mono, tabbed Settings, a tabbed result screen, and kept both HUD buttons (section 8). The token foundation is implemented (`src/ui/ui_style.gd`, `src/ui/chamfer_stylebox.gd`, the bundled fonts, the Theme at Main, both widget kits ported); the screen layouts of section 4 are built (section 7). Section 9 (2026-11-20) replaces the look with "Dark Stage", phase by phase; see its status. Spec sections 15.15 (visual style tokens) and 15.16 (layout rules) of `2026-05-14-operator-matrix-design.md` summarise this document, and the 8.3 sketch points to them.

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

### 2.A "Night Instrument" (recommended in the proposal; not chosen)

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

### 2.C "Synth Console" (chosen by the owner, 2026-11-17)

**Note:** the values in this table are the first draft. The approved values are in section 3.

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

### 2.D Recommendation and decision

**Owner decision, 2026-11-17: direction C, "Synth Console".** The trade-offs listed under 2.C were resolved while turning it into tokens (section 3.0): the cyan and hot-pink accents became violet and lime, far from every operator and particle hue; glow and scanlines became faint, still geometry with no bloom and no shader; chamfers became a custom StyleBox; and the board keeps its own drawing, so only its framing changes. The 2.C table above is the first draft; section 3 holds the values in use.

The proposal had recommended this:

**Direction A, "Night Instrument".** It meets every constraint with the least churn, keeps everything the owner wants kept, fixes the real problems (two kits, no font, no scale, overflowing screens) and gives the game a written, consistent style. B and C are worth having seen, but each needs the board colours or the backdrop rethought, which is a far larger change than a UI pass. Ideas worth borrowing: B's hatched disabled state (a pattern, not just a dim colour) and C's LED-style wave pips (already close to what exists).

---

## 3. Token system (approved direction C, "Synth Console")

**Implemented.** One script holds every token: **`src/ui/ui_style.gd`** (`const UiStyle := preload("res://src/ui/ui_style.gd")`; pure static, reads `SettingsManager` at call time, defaults without it). It builds one Godot **`Theme`** in code (`UiStyle.theme()`, cached per high contrast / colour-blind mode / font scale) with type variations, and Main assigns it to itself and to the window, so every screen, tooltip and popup inherits it. `theme_palette.gd` and the Shell kit in `main.gd` now read their colours, fonts and boxes from it, so the two kits draw the same shapes (F1). Custom-drawn controls (board, gauge, keycaps, stars, pictograms) read the same tokens. The chamfered shape is **`src/ui/chamfer_stylebox.gd`**, a custom `StyleBox`. The unit test is `tests/unit/test_ui_style.gd`.

Token names are `group.name`. Values are logical pixels at the 1280×720 base size and font scale 1.0.

### 3.0 Design calls made by the implementer

The owner chose the direction, the fonts and the layouts of Settings and the result screen (section 8). These five calls were mine, made while turning direction C into tokens, and the owner may overrule any of them:

1. **Chrome accents get their own hues.** The 2.C draft used neon cyan and hot pink, which are the Subtractor (#06b6d4) and Multiplier (#ec4899). The accent is violet #b17cff and the "signal" (lit LEDs, active traces, the Pulse key, "good") is lime #a8f04a. Every token in `UiStyle.CHROME_ACCENTS` (accent, signal, action.pulse, status.good, status.warn, star.fill) is checked by the unit test: at least ΔE 20 (CIE76, Machado simulation) from every operator and particle colour in every colour-vision mode and both contrast modes, and, when saturated, at least 30° of hue from every board colour. Contrast is 4.5:1 for text and 3:1 for outlines and graphics, and **every pair in `UiStyle.CONTRAST_PAIRS` is computed by the test** in every mode, so a later colour change cannot fail silently. The selected-tab accent and the focus ring also differ by at least `ACCENT_FOCUS_MIN_RATIO` (1.4:1), so a selected tab never looks focused.
   *Token changes made by the review (2026-11-17):* the first build reused board hues for four chrome roles. `action.pulse` / `status.good` #34d399 (16° from the Divider #10b981) became the signal lime #a8f04a (HC #c8ff6e); `status.warn` #fbbf24 (5° from the Adder #f59e0b) became pale orchid #f0a6ff (HC #f5c2ff); `star.fill` #eab308 (the yellow particle itself) became pale gold #fff1c2, which reads as "lit" by lightness, not hue; the HC unearned star #ffffff (the same as an earned outline) became #a6a6a6; the HC accent #d4bcff (1.30:1 against the yellow focus ring) became #c0a0f8 (1.68:1). Values were found by search against the test, not by eye.
2. **No flashing; glow and scanlines are decoration.** Glow is one soft band outside a shape, breathing once per 4 s (half a music phrase) between alpha 0.10 and 0.22. Scanlines are static lines, alpha 0.035, every 3 px. Both are plain geometry (no shader, no bloom), so they cost nothing on the GL Compatibility web renderer. **Reduced-motion ruling:** a breathing halo is motion, and a held halo or a scanline texture carries no information, so under reduced motion there is no glow (`glow_color()` is transparent, buttons drop their glow) and no scanlines (`draw_scanlines()` draws nothing); lit LEDs and traces stay as solid fills. In high contrast there is no glow and no scanlines either.
3. **Chamfered corners come from a custom StyleBox** (`chamfer_stylebox.gd`), not from `StyleBoxFlat` with `corner_detail = 1`. It draws mitred outlines with triangle arrays, keeps the cut at most a third of the short side, and its `_test_mask` follows the cut. Unit-tested: 45° geometry, minimum size, mask, drawing at sizes from 0 to large without errors, and `changed` on every property.
4. **High contrast and the colour-blind modes have their own token values** instead of switching colours in code. High contrast keeps spec 14.6 (#1a1a1a screen, black panels, white edges, yellow focus). Under protanopia and deuteranopia every violet or lilac reads as the blue particle (the search found none that reaches ΔE 20) and lime as the yellow one, so those modes use a mid leaf-green accent #88d070, a pale lime signal #ddff99 (it differs from the accent by lightness) and a dark amber warn #c86818 (the board's yellows are all light). Under tritanopia the orchid warn reads as the pink particle, so that mode has a magenta warn #e818f0.
5. **The board stays the hero.** Only its framing changes (panel, rail, buttons, fonts). Cells, operators, particles, sources, collectors and the chaos backdrop keep their own colours and drawing.

### 3.1 Colour

| Token | Normal | High contrast | Use |
|---|---|---|---|
| `bg.base` | #05060a | #1a1a1a | screen background |
| `bg.grid` | #10131f | #3a3a6a | menu background grid |
| `surface.panel` | #0c0e16 | #000000 | panels, HUD rail, dialogs |
| `surface.raised` | #141826 | #0d0d0d | buttons, rows, cards |
| `surface.hover` | #1d2236 | #262626 | hover / pressed fill, keycap face |
| `surface.cell` | #08090f | #0b0b0b | empty grid cell |
| `surface.wall` | #262b40 | #6a6a6a | wall cells |
| `line.subtle` | #252a40 | #8c8c8c | decorative panel and rail edge (never a control) |
| `line.control` | #6e76a3 | #ffffff | every control edge: buttons, inputs, tabs, cards, setting rows, insets (≥ 3:1) |
| `line.grid` | #151a2b | #3a3a6a | grid lines |
| `line.board` | #2c3350 | #ffffff | cell border |
| `text.primary` | #eef0ff | #ffffff | body text, labels |
| `text.secondary` | #a3abcf | #e6e6e6 | help text, captions |
| `text.disabled` | #8189ad | #a6a6a6 | disabled controls (exempt, kept ≥ 4.5 anyway) |
| `accent` | #b17cff | #c0a0f8 | headings, selection, active tab |
| `on.accent` | #05060a | #000000 | text on accent fill |
| `signal` | #a8f04a | #c8ff6e | lit LEDs, active traces |
| `signal.off` | #232838 | #3a3a3a | unlit LED |
| `action.primary` | = `accent` | #ffffff | primary button fill |
| `on.primary` | #05060a | #000000 | text on the primary button |
| `action.pulse` | #a8f04a | #c8ff6e | Pulse button edge and tint |
| `focus.ring` | #ffffff | #ffe14d | every focus ring |
| `focus.gap` | #05060a | #000000 | gap between ring and a filled control |
| `status.good` | #a8f04a | #c8ff6e | success, equilibrium |
| `status.danger` | #ff7a7a | #ff6b6b | danger **text** and outlines |
| `status.danger.fill` | #dc2626 | #ff5a5a | fills only, never text |
| `status.warn` | #f0a6ff | #f5c2ff | countdown last 10 s, warnings, combo highlights |
| `status.stasis` | #9ca3af | #d1d5db | stasis |
| `gauge.chaos` | #ef4444 | #ff5a5a | gauge bar |
| `gauge.chaos.text` | #ff8a8a | #ff6b6b | "Chaos 32%" label |
| `gauge.order` | #3b82f6 | #5aa0ff | gauge bar |
| `gauge.order.text` | #7aa7ff | #5aa0ff | "Order 68%" label |
| `star.fill` | #fff1c2 | #fff1c2 | earned star |
| `star.empty` | #7c84ad | #a6a6a6 | unearned star outline (smaller than an earned star) |
| `op.*`, `particle.*` | spec 8.1 / 14.3 | same | unchanged, not tokens of this script |

**Dark Stage tokens** (section 9, Phase 1, the board only; added 2026-11-20, no existing token changed):

| Token | Normal | High contrast | Use |
|---|---|---|---|
| `board.bg` | #030304 | #000000 | the board's ground |
| `board.grid` | #1a1a3a | #3a3a6a | board grid lines |
| `surface.glass` | white at 5 % | #0b0b0b | pill and cell fill |
| `glass.highlight` | white at 16 % | none (alpha 0) | pill and cell top edge |
| `light.solus` | #fff4e0 | #ffffff | warm light: a lit pill, the Observer light, the particle core, the cursor halo (≥ 3:1 on `board.bg`) |
| `stage.fill` | #fff4e0 | #ffffff | the filled pill: Pulse, Continue on the splash and Play on the title (≥ 3:1 on `board.bg`; a `CHROME_ACCENTS` token; Phase 3 folds it into `action.primary`) |
| `stage.chaos` | #6619ff | #6e19ff | chaos on the stage (the Overlord flash), never red (≥ 3:1 on `board.bg`; a `CHROME_ACCENTS` token) |
| `stage.muted` | #8f979c | #a6a6a6 | quiet marks: a lost particle, a refused cell (≥ 3:1 on `board.bg`) |

No light rises from 0 to full or falls from full to 0 in less than `UiStyle.LIGHT_EASE_MIN` = 0.5 s.

**Colour-blind overrides** (`UiStyle.COLOR_BLIND_OVERRIDES`, both contrast modes; only `CHROME_ACCENTS` tokens may be overridden, which the test checks): deuteranopia and protanopia set `accent` #88d070, `signal` / `action.pulse` / `status.good` #ddff99 and `status.warn` #c86818 (in normal mode `action.primary` follows the accent); tritanopia sets `status.warn` #e818f0 and keeps the rest.

**Distance from the board** (minimum CIE76 ΔE to any operator or particle colour, after Machado simulation; the test needs 20):

| Token | normal vision | deuteranopia | protanopia | tritanopia |
|---|---|---|---|---|
| `accent` (HC) | 30.6 (31.7) | 26.2 | 24.4 | 33.6 (31.7) |
| `signal` (HC) | 37.1 (39.6) | 37.3 | 34.6 | 27.9 (36.4) |
| `status.warn` (HC) | 42.5 (51.2) | 23.9 | 24.7 | 22.8 |
| `star.fill` | 57.5 | 32.9 | 24.6 | 32.6 |

Hue gaps in normal vision: accent 47°, signal 41°, warn 40° (HC accent 45°, signal 37°); the stars and the HC warn are pale enough (saturation under 0.25) that hue does not apply.

An unknown token returns magenta and logs a warning, so a typo shows at once.

### 3.2 Type

Fonts, bundled under `assets/fonts/` with their OFL licence texts and used on every platform (the `SystemFont` fallback is gone):

- **Space Grotesk** variable (`SpaceGrotesk-Variable.ttf`, 137 KB) for all UI text: `UiStyle.font(weight)`.
- **JetBrains Mono** variable (`JetBrainsMono-Variable.ttf`, 187 KB) for numbers, scores, timers, badges and keycaps: `UiStyle.mono_font(weight)`.

Each weight is a cached `FontVariation` whose `variation_opentype` is keyed by the **integer** OpenType tag of `wght` (`UiStyle.weight_tag()`, from `TextServer.name_to_tag("wght")`). Godot silently ignores a String key, so the first build drew every weight at the font's default 400; `test_weights_change_the_rendered_glyphs` now measures that 700 is wider than 300. Weights used: 400 regular, 500 medium, 600 semibold, 700 bold (800 for the mono keycap face). Web download grows by about 324 KB.

| Step | Size / line height | Weight | Face | Use |
|---|---|---|---|---|
| `caption` | 14 / 20 | 600 | UI | section titles, small print |
| `body` | 16 / 24 | 400 | UI | help text, mistake details, status line |
| `label` | 18 / 24 | 600 | UI | buttons, row titles, card titles |
| `heading` | 22 / 28 | 700 | UI | section headings, HUD level name |
| `title` | 32 / 40 | 700 | UI | screen titles, result outcome |
| `display` | 52 / 60 | 700 | UI | game name, "Overload" / "Level complete" |
| `numeric` | 16 | 500 | Mono | counts, timers |
| `numeric.large` | 22 | 700 | Mono | score |
| `keycap` | 14 | 700 | Mono | keycaps |

Every text size is `step × font_scale` (0.8–2.0), rounded, never under 12 px (`MIN_TEXT_PX`): `UiStyle.type_px(step)` for a type step, `UiStyle.text_px(base)` (and `ThemePalette.font_size(base)`) for any other text size. Sizes and gaps that are not text use `UiStyle.px(base)`, which scales the same way with a floor of 8 px, so small geometry (pip gaps, keycap separation) does not jump to 12.

### 3.3 Spacing, size, shape, motion

| Constant | Value | Use |
|---|---|---|
| `SPACE_1` … `SPACE_12` | 4, 8, 12, 16, 24, 32, 48 | 4 px grid |
| `SIZE_TARGET` / `SIZE_BUTTON` | 44 | minimum pressable side, standard button |
| `SIZE_BUTTON_PRIMARY` | 56 | Pulse, Continue, Retry / Next level |
| `SIZE_TAB` | 44 | tab height |
| `SIZE_RAIL` / `SIZE_RAIL_MAX` | 392 / 480 | HUD rail width at scale 1.0 / maximum |
| `SIZE_CONTENT_MAX` | 960 | widest menu column |
| `CUT_S` | 4 | 45° cut on chips, keycaps, pips |
| `CUT_M` | 6 | buttons, rows, tabs |
| `CUT_L` | 12 | panels, cards, dialogs |
| `BORDER_SUBTLE` | 1 | decorative edge |
| `BORDER_CONTROL` | 2 | control edge |
| `BORDER_FOCUS` | 3 (HC 4) | focus ring, drawn outside the control |
| `FOCUS_GAP` | 2 | dark band between ring and a filled control |
| `MOTION_FAST` / `BASE` / `SLOW` | 0.12 / 0.18 / 0.32 s | hover / screen fade / reveals; `motion(sec)` is 0 under reduced motion |
| `GLOW_PERIOD` | 4 s | one breath per half music phrase |
| `GLOW_ALPHA_MIN` / `MAX` | 0.10 / 0.22 | glow strength; none under reduced motion or in HC |
| `GLOW_WIDTH` | 4 | halo width |
| `SCANLINE_STEP` / `SCANLINE_ALPHA` | 3 px / 0.035 | static scanlines; none under reduced motion or in HC |

A `radius` passed to the old helper `ThemePalette.panel_stylebox` maps to a cut: 0 none, below 6 `CUT_S`, below 10 `CUT_M`, otherwise `CUT_L`.

### 3.4 Widget variations (Theme type variations)

Set `theme_type_variation` to the constant; the name string is the same as the constant's value.

| Constant (name) | Base | Look |
|---|---|---|
| (none) | Button | `surface.raised`, 2 px `line.control`, cut 6; hover `surface.hover` + accent edge; disabled `surface.panel`, `text.disabled` |
| `BUTTON_PRIMARY` (`ButtonPrimary`) | Button | fill `action.primary`, text `on.primary`, height 56 |
| `BUTTON_PULSE` (`ButtonPulse`) | Button | `action.pulse` edge and tint |
| `BUTTON_PULSE_COMPACT` (`ButtonPulseCompact`) | `BUTTON_PULSE` | the Pulse / Skip key of the compact HUD: 4 px vertical padding, so it stays one 44–46 px row beside the timer |
| `BUTTON_RAIL` (`ButtonRail`) | Button | the HUD's small buttons (Hint, Restart, Menu, Settings, Rotate, Remove, the mistakes toggle): the base button's look with rail button text (15 x font scale) and 6 px vertical padding; 44 px tall |
| `BUTTON_DANGER` (`ButtonDanger`) | Button | edge and text `status.danger` |
| `BUTTON_QUIET` (`ButtonQuiet`) | Button | no fill or edge until hover / focus |
| `BUTTON_CARD`, `BUTTON_CARD_DIM` | Button | level card, cut 12, 2 px `line.control` edge; dim (locked) has a darker fill, never a translucent modulate |
| `BUTTON_TAB` (`ButtonTab`) | Button | a tab, top corners cut, `line.control` edge; active (pressed) = `surface.raised` fill with a 2 px accent edge. `UiStyle.style_led_tab(button, lit)` adds the LED space and draws an LED that is lit on the selected tab, so selection is never colour alone (also in HC, where both edges are white) |
| `PANEL_CHAMFER`, `PANEL_RAIL` | PanelContainer | `surface.panel`, 1 px `line.subtle` (2 px `line.control` in HC), cut 12 on the top-left and bottom-right corners; padding 24 / 16 |
| `PANEL_RAIL_COMPACT` (`PanelRailCompact`) | PanelContainer | the rail in the compact layout: cut 8, padding 10 / 8 (`COMPACT_RAIL_PAD`, `COMPACT_RAIL_PAD_Y`) |
| `PANEL_ROW`, `PANEL_ROW_ACTIVE` | PanelContainer | settings / mistake row, `line.control` edge; active has the focus ring |
| `PANEL_NOTE`, `PANEL_INSET` | PanelContainer | notes (also the screen-reader text toast and the board's flash plate), sunken areas (`line.control` edge) |
| `CHIP` (`Chip`) | PanelContainer | cut 4, 1 px edge, padding 4/8 |
| `KEYCAP` (`Keycap`) | PanelContainer | keycap box with a raised bottom edge |
| `LABEL_BODY`, `LABEL_CAPTION`, `LABEL_MUTED`, `LABEL_ACCENT`, `LABEL_GOOD`, `LABEL_DANGER`, `LABEL_WARN` | Label | type step and colour |
| `LABEL_NUMERIC`, `LABEL_NUMERIC_LARGE` | Label | JetBrains Mono |
| ~~`LABEL_SECTION` (`LabelSection`)~~ | — | **Removed (2026-11-17).** The rail has no section titles any more (4.3 item 5), so nothing used it. The `section` type step (12 / 16, 700, mono) stays: it sizes the small mono capitals that widgets draw themselves, such as the wave readout's "NEXT WAVE" heading in `text.secondary` (`WaveIndicator.HEADING_FONT`, tested equal) |
| `LABEL_STATUS`, `LABEL_STATUS_ERROR` | Label | the HUD status line: caption step in `text.secondary`, or `status.danger` for a refused action |
| `LABEL_READOUT_ACCENT`, `LABEL_READOUT_GOOD` | Label | the score's combo line: small mono readouts in `accent` (multiplier) / `status.good` (gain) |
| `LABEL_STEP` (`LabelStep`) | Label | "Step 2 of 5" under the tutorial picture: JetBrains Mono, numeric step |
| `HEADER_SMALL`, `HEADER_LARGE`, `HEADER_TITLE`, `HEADER_DISPLAY` | Label | heading, title, display steps |

Base types styled directly: Label, RichTextLabel, Button, OptionButton, MenuButton, CheckButton, CheckBox, PanelContainer, Panel, separators, box containers, TabContainer, TabBar, sliders, scroll bars, ScrollContainer, LineEdit, ProgressBar, tooltips, PopupMenu, PopupPanel.

Box builders for code that draws or overrides: `UiStyle.box(fill, edge, edge_width, cut, pad_h, pad_v, corners)`, `button_box(kind, state, tint)` (kinds `button`, `primary`, `pulse`, `danger`, `quiet`, `card`, `card_dim`, `tab`; states `normal`, `hover`, `pressed`, `hover_pressed`, `disabled`, `focus`), `button_font_colors(kind)`, `panel_box(kind)` (`panel`, `rail`, `rail_compact`, `row`, `row_active`, `note`, `inset`, `chip`, `keycap`, `tooltip`, `clear`), `focus_box(cut, corners)`. Lit details: `draw_led()`, `draw_scanlines()`, `glow_color()`, `style_led_tab()`, `chevron_texture()` (the OptionButton arrow, drawn as a 45° chevron so no glyph is needed).

---

## 4. Screen layouts at 1280×720

All sketches are to scale in spirit: one character ≈ 10 px across, one line ≈ 24 px down. Sizes are at font scale 1.0. The window keeps `canvas_items` stretch with the 1280×720 base, as now.

### 4.1 Title screen (kept; tokens and font only)

```
+--------------------------------------------------------------------------------+
|  bg.base + bg.grid lines + drifting particle shapes (still with reduced motion)|
|                                                                                |
|                 +--------------------------------------------+   Panel 688 w   |
|                 |            [+] [-] [*] [/]   operator tiles |   cut 12        |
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

**As built:** the menu panel is `PANEL_CHAMFER` with a `PanelTrace` on top: two accent traces along its cut corners and a signal LED where the top trace ends; the traces' halo breathes with `glow_level()` (none under reduced motion or in high contrast, where the traces are solid). The four operator tiles are lit sockets in their operator colours. The title uses `HEADER_DISPLAY`; the star count is JetBrains Mono with a `star.fill` star. The key hint is one `KeyHintCaps` rich label of keycaps whose `accessibility_name` is the same sentence as plain text (`key_hint_text()`); there is no separate plain-text label. Background: the faint grid, drifting particle shapes (still under reduced motion, none in high contrast) and static scanlines (none under reduced motion or in high contrast). Quit shows on desktop only.

**As built, fit (2026-11-17):** the title screen never scrolls (5.4 names no scroll region for it). `_fit_compact()` in `src/menus/title_screen.gd` tries these tiers in order and keeps the first whose panel fits the window's height (`fit_tier`):

1. **Normal:** gaps 12 (8 compact), the panel 12 (4 compact) from the window edge.
2. **Tight:** gaps 4, the panel 4 from the edge with 12 / 8 padding; the pitch and the key hint wrap as wide as 600 × font scale (or the window) allows, so they take fewer lines.
3. The game name at the `title` step instead of `display`.
4. The operator tiles and the rule are hidden (decoration only).
5. The game name at the `heading` step.
6. Level select, Settings and Quit side by side in one row (`MenuRow`) under Play, when they fit the column. Up/Down still walk the menu in order, Left/Right walk the row, and a focused button keeps the focus when it moves.

Measured: 1280×720 needs step 2 (tight) at font scale 1.5 and 2.0; 960×540 needs step 4 (no tiles) at 1.5 and step 6 (one row) at 2.0; everything else is step 1. Every case from 0.8 to 2.0, at 1280×720, 1024×600 and 960×540, fits with buttons at least 44 px tall and no text under 12 px (`tests/ui/test_menus_smoke.gd`, `screens/shots.gd`). On every window the game name's type also shrinks until it fits on one line, and the pitch wraps narrower than 600 px when it must. The scroll container stays only as a safety net.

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

**As built:** cards are `BUTTON_CARD` (open) / `BUTTON_CARD_DIM` (locked, darker fill) with a 2 px `line.control` edge and **no translucent dimming**, so a locked card's text keeps full contrast. Each card shows its channel number in mono, a status pip (a lit signal LED once a level has a star, a dark socket LED for an open level not cleared yet, a lock pictogram when locked, the word "Soon" when the file is missing), its name, three LED star pips (an earned star is a filled `star.fill` star; an unearned one is a smaller outline in `star.empty`, so earned and unearned differ by size and fill, not colour) and its best score. Cards are a little shorter than drawn above, so **all five worlds fit 1280×720 without scrolling** at font scale 1.0; at larger scales each card stacks its lines, names wrap instead of eliding, and the list scrolls and follows the focus. The bottom readout ("DetailLabel") explains a locked or coming-soon card when it is pressed.

### 4.3 Game board + HUD (restructured rail; Menu and Settings both kept)

```
+------------------------------------------------------+-------------------------+
|                                                      | Lv 25: The Operator ... | heading, 1 line,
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

**As built (2026-11-17):**

- **No "OPERATORS" title** (item 5) at any size or font scale. The tray (`OperatorTray`, an `HBoxContainer`) has the accessible name "Operators". godot-aria mirrors only buttons, ranges and labels on the web, so `src/ui/aria_support.gd` (`described()`, `group_name()`) gives the first Button or Range inside a named container that group as context: on the web the tray's first button is described "Operators: Merges particles …".
- **The level line** (item 3) reads "Level 25: The Operator Matrix" when that fits on one line, else "Lv 25: The Operator Matrix" (the same "Lv N: name" form as the sketch above), and the label cuts that with "…" if it is still too long (`Hud.short_level_title()`). The accessible name is always the full title plus the world ("Level 25: The Operator Matrix. World: …"). The tooltip is the line's whole, uncut text plus the world on a second line (`Hud.level_tooltip()`), so an elided name is always reachable and the layout measurer (5.4) does not count it as cut.
- **Rail widths** (3.3): `SIZE_RAIL` 392 at font scale 1.0, growing linearly to `SIZE_RAIL_MAX` 480 at font scale 1.5 and staying there above it (`Hud.rail_width_at()`, never more than half the window). In the compact layout (7.1) the rail is `COMPACT_RAIL_MIN` 400 at every font scale (a few pixels more only when its buttons need them, never more than 480), so grid cells keep 44 px.

### 4.4 Result screen: win

**Owner decision (2026-11-17): the result screen has two tabs, "Summary" and "What went wrong", and fits 720 px.** The left column below (outcome, stars, score) never scrolls at font scale 1.0 (it scrolls inside itself only at large scales). **As built, the buttons are not in the left column:** they sit in a full-width footer under both columns, always on screen, with the main action (Next level, or Retry) larger, primary-styled and exactly centred, and the other buttons in equal slots left and right of it (or on a centred row below when they do not fit). The right column becomes a tab container with the `ButtonTab` look: "Summary" holds the breakdown and time, "What went wrong" holds the mistake rows and the pattern you missed. A 3-star win opens on Summary; anything else opens on What went wrong. Ctrl+Tab and Left / Right on the tab bar switch tabs, as in Settings (4.6), and each tab has a screen-reader name ("What went wrong, tab 2 of 2, selected"). A tab page scrolls inside itself only when it must; the screen never exceeds 720 px at font scale 1.0.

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

(The sketch shows the first plan, with the buttons in the left column; the built screen moves them to the full-width footer described above.) Each tab carries an LED, lit on the open tab (`UiStyle.style_led_tab`), so the open tab is never shown by colour alone, high contrast included. A 3-star win has no "What went wrong" tab, so its tab bar is hidden. The Ctrl+Tab hint beside the tabs is not shown on the web, where the browser keeps Ctrl+Tab. Left column total without buttons: about 300 px. Right column: up to 592 px visible; a 3-star win (6 breakdown rows + up to 8 time rows) is about 520 px.

### 4.5 Result screen: fail (and wins below 3 stars)

Same tabs as 4.4: this is the "What went wrong" tab, open by default on a fail or a win below 3 stars.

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
- Breakdown and Time are on the "Summary" tab (owner decision), not behind a Details button; the Details row in the sketch above is replaced by the tab bar at the top of the right column.
- Right column at scale 1.0, fail with 6 mistakes: 28 + 48 + 424 + 24 + 16 + 80 + 16 + 44 = 680. That is 88 px more than the 592 visible, so the right column scrolls a little in the worst case, inside its own region; the outcome, score and buttons on the left never move. Typical fails (≤ 4 mistakes) fit without scrolling. **Page height drops from 1282 px to 656 px.**
- Focus (as built): the main action in the footer has the first focus; Left / Right move along the footer buttons. Up from the buttons goes to the last row of the open page; Up from the first row reaches the tab bar; Down from the last row comes back to the main button. Ctrl+Tab / Ctrl+Shift+Tab switch tabs from anywhere (not on the web); on the tab bar Left / Right switch tabs and Down enters the page.

### 4.6 Settings (one tab per category; owner decision 2026-11-17)

```
+--------------------------------------------------------------------------------+
| [Back]  Settings                                                               |  header 72
|--------------------------------------------------------------------------------|
|  /Display\ Motion & time  Sound  Screen reader  Controls  Progress             |  TabBar 44
|  +---------------------------------------------------------------------------+ |  (ButtonTab look)
|  | High contrast                                                   [ Off  o] | |  Row 64
|  | Stronger borders, plain background, white text.                          | |
|  |---------------------------------------------------------------------------| |
|  | Font scale                                      [====o--------]    100%   | |
|  | Text size, from 80 to 200 percent.                                        | |
|  |---------------------------------------------------------------------------| |
|  | Colour-blind mode     o # ^ <>                     [ Off              v]  | |
|  | Particles also always differ by shape.                                    | |
|  +---------------------------------------------------------------------------+ |
|                 tab page 1184 w, at most 520 tall, scrolls only if needed      |
|--------------------------------------------------------------------------------|
| [Ctrl]+[Tab] next tab  [Up][Down] move  [Left][Right] change  [Esc] back       |  footer 40, 1 line
+--------------------------------------------------------------------------------+
```

Categories and their rows (from today's 17 rows + 14 key rows):

| Tab | Rows | Height at 1.0 |
|---|---|---|
| Display | High contrast, Font scale, Colour-blind mode (with the four particle shapes in the current colours beside the menu) | 3 × 72 = 216 |
| Motion & time | Reduced motion, Auto-pulse timer | 2 × 72 = 144 |
| Sound | Mute, Sound effects volume, Music volume | 216 |
| Screen reader | Screen-reader announcements, Show announcements as text | 144 |
| Controls | one row per action (48 px each, 14 actions) + Reset all controls | 14 × 48 + 56 = 728 (scrolls inside the tab page) |
| Progress | Reset progress (danger button, confirm step) | 72 |

**Fits 1280×720** at font scale 1.0: header 72 + tabs 44 + page ≤ 520 + footer 40 + margins = 720. Every tab except Controls fits without scrolling; Controls scrolls inside its page. Help texts are one line at scale 1.0 (full text stays in the accessible description). **Tallest scrolling region: 728 px (Controls) instead of a 2392 px page.**

Navigation (owner decision):

- **Ctrl+Tab / Ctrl+Shift+Tab** switch to the next / previous tab from anywhere on the screen.
- With focus on the tab bar, **Left / Right** switch tabs (wrapping) and **Down** enters the page; **Up** from the first row returns to the tab bar. Escape leaves Settings.
- Each tab has a screen-reader name: "Display, tab 1 of 6, selected". Switching tabs announces the tab name and its first row.
- The first opening shows Display; after that the **last selected tab is remembered for the session** (a static variable, not saved to disk), from the title and from the board alike.
- There is **no live-preview row**: every setting applies at once to the whole screen, which is the preview; the colour-blind row shows the four particle shapes in the current colours.
- Tab / Shift+Tab: the tab bar is one stop (the selected tab), then every control of the open page in order (a Controls row expands to Change / Add / Clear / Reset), then Back, so Tab alone reaches every setting.
- The footer holds the status line and the key hint (keycaps). On the web the hint names Left / Right on the tab bar instead of Ctrl+Tab. Above font scale 1.3 the hint moves to the end of the scrolled page.
- Tab bar (as built): a row of Buttons with the `ButtonTab` look (top corners cut, `line.control` edge, the selected tab raised with an accent edge) plus an LED that is lit on the selected tab (`UiStyle.style_led_tab`), so selection is never colour alone. Not a `TabBar` / `TabContainer`, so focus, names and the Ctrl+Tab handling stay in our hands.

### 4.7 Overlays that stay as they are

The tutorial overlay (15.10), the hint chip and overlay (15.17), the replay banner, the end banner and the pause menu keep their layout; they take the new tokens and font only.

---

## 5. Accessibility constraints

### 5.1 Contrast (WCAG 2.2, computed with the WCAG relative-luminance formula)

Text needs 4.5:1 (3:1 for 24 px+ or 19 px Bold; we hold all text to 4.5). Control edges, focus rings, gauge bars and star outlines need 3:1 against what is next to them. Every pair below is in `UiStyle.CONTRAST_PAIRS` and is recomputed by `tests/unit/test_ui_style.gd` (`test_contrast_pairs_pass_in_every_mode`) in normal and high contrast and in every colour-blind mode.

**Normal mode** (ratio against each surface)

| Foreground | Need | `bg.base` #05060a | `surface.panel` #0c0e16 | `surface.raised` #141826 | `surface.hover` #1d2236 |
|---|---|---|---|---|---|
| `text.primary` #eef0ff | 4.5 | 17.88 | 17.01 | 15.60 | 13.90 |
| `text.secondary` #a3abcf | 4.5 | 8.95 | 8.52 | 7.81 | 6.96 |
| `text.disabled` #8189ad | exempt (kept ≥ 4.5) | 5.90 | 5.61 | 5.15 | 4.58 |
| `accent` #b17cff | 4.5 | 6.94 | 6.60 | 6.06 | 5.39 |
| `signal` #a8f04a | 4.5 | 14.69 | 13.97 | 12.81 | 11.41 |
| `status.good` #a8f04a | 4.5 | 14.69 | 13.97 | 12.81 | 11.41 |
| `status.danger` #ff7a7a | 4.5 | 8.02 | 7.63 | 7.00 | 6.23 |
| `status.warn` #f0a6ff | 4.5 | 11.19 | 10.65 | 9.76 | 8.70 |
| `status.stasis` #9ca3af | 4.5 | 7.98 | 7.59 | 6.96 | 6.20 |
| `gauge.chaos.text` #ff8a8a | 4.5 | 8.93 | 8.49 | 7.79 | 6.94 |
| `gauge.order.text` #7aa7ff | 4.5 | 8.49 | 8.07 | 7.40 | 6.59 |
| `line.control` #6e76a3 | 3 | 4.61 | 4.39 | 4.02 | 3.58 |
| `focus.ring` #ffffff | 3 | 20.25 | 19.27 | 17.67 | 15.74 |
| `gauge.chaos` #ef4444 (bar) | 3 | 5.38 | 5.12 | 4.70 | 4.18 |
| `gauge.order` #3b82f6 (bar) | 3 | 5.51 | 5.24 | 4.80 | 4.28 |
| `star.fill` #fff1c2 | 3 | 17.95 | 17.08 | 15.66 | 13.95 |
| `star.empty` #7c84ad | 3 | 5.56 | 5.29 | 4.85 | 4.32 |

Also: `on.accent` / `on.primary` #05060a on `accent` #b17cff 6.94; `text.primary` on `surface.cell` 17.56; `line.control` on `surface.cell` 4.53. Colour-blind overrides: #88d070 on `bg.base` 10.90, against the white focus ring 1.86 and the yellow one 1.43; #c86818 on `surface.raised` 4.59; #e818f0 on `surface.raised` 4.90.

Decorative lines (`line.subtle`, grid lines) are below 3:1 on purpose: they do not identify a control, and every control has a `line.control` edge or a fill that does. The review found tabs, setting rows, the inset and level cards still on `line.subtle` (or a 0.55-alpha `line.control`); they now all use `line.control`, and `test_control_edges_meet_three_to_one` reads the edges from the built boxes. The focus ring on the primary button sits outside it with a 2 px `focus.gap`, so the ring is measured against the panel (19.27), not against the violet fill.

**High contrast mode**

| Foreground | Background | Ratio |
|---|---|---|
| `text.primary` #ffffff | `surface.panel` #000000 | 21.00 |
| `text.primary` #ffffff | `bg.base` #1a1a1a | 17.40 |
| `text.secondary` #e6e6e6 | `surface.panel` | 16.83 |
| `text.disabled` #a6a6a6 | `surface.hover` #262626 | 6.22 |
| `accent` #c0a0f8 | `surface.panel` | 9.63 |
| `accent` #c0a0f8 | `focus.ring` #ffe14d | 1.68 (≥ 1.4, `ACCENT_FOCUS_MIN_RATIO`) |
| `star.empty` #a6a6a6 | `surface.panel` | 8.63 |
| `status.danger` #ff6b6b | `surface.panel` | 7.57 |
| `status.danger` #ff6b6b | `surface.hover` | 5.45 |
| `focus.ring` #ffe14d | `bg.base` | 13.37 |
| `gauge.chaos` #ff5a5a | `surface.hover` | 4.95 |
| `on.primary` #000000 | `action.primary` #ffffff | 21.00 |
| `line.control` #ffffff | `surface.panel` | 21.00 |

In high contrast the primary button is white with black text, so it differs from the yellow focus ring (the old Shell swapped the ring colour as a special case; that case is gone).

**Found by the audit and fixed by these tokens:** `COLOR_OVERLOAD` #dc2626 as text on panel 3.82 → `status.danger` #ff7a7a 7.63; `muted` #6b7280 as text 3.81 → `status.stasis` #9ca3af 7.59; empty star #4b4f7a 2.31 → #7c84ad 5.29.

### 5.2 Focus ring

One ring everywhere: `BORDER_FOCUS` 3 px (4 in high contrast), drawn **outside** the control with `expand_margin` 3, as a chamfered box with the control's cut (`UiStyle.focus_box`), colour `focus.ring`, and a 2 px `focus.gap` ring between it and filled controls. The grid's cell cursor uses the same colour and width (corner brackets stay, since they also show the cursor on a cell that is itself framed). Focus is never shown by colour change alone. Focus moves never animate (no sliding ring), so reduced motion needs no special case.

### 5.3 Reduced motion

- Screen fades (`motion.base`) become instant cuts.
- Hover/press tweens become instant state changes.
- Star reveal: all earned stars appear at once, no overshoot.
- Title-screen drifting particles: still.
- Chaos backdrop, tutorial, hints, pulse timer: as 15.13, 15.10, 15.17, 15.14 already rule (still image, still caption, still glow, stepped bar).
- Glow on lit chrome (3.0, call 2) is **off** (ruling of 2026-11-17: a held halo still reads as an effect and carries no information), and there are no scanlines; LEDs and traces stay as solid fills.
- Nothing in this design adds motion that is not listed here.

### 5.4 Font scale 0.8–2.0

- Every text size scales and never goes under 12 px (`text_px` / `type_px`); geometry scales with `px` (floor 8).
- Layouts must hold at 0.8, 1.0, 1.5 and 2.0 at 1280×720 with **no clipped text and no page-level horizontal scroll**. Vertical scroll is allowed only in the regions named in section 4 (level grid, HUD info, the result screen's tab pages, the Settings tab pages, the Controls list).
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

## 7. Implementation status (2026-11-17, after review)

Built:

1. **Foundation.** Fonts under `assets/fonts/` (Space Grotesk, JetBrains Mono, OFL texts), weights keyed by the integer `wght` tag. `src/ui/ui_style.gd` (tokens, type scale, sizes, motion, box builders, LEDs, LED tabs, chevron, Theme builder) and `src/ui/chamfer_stylebox.gd`. Main applies `UiStyle.theme()` and rebuilds it when high contrast, font scale or colour-blind mode change. `theme_palette.gd` and the Shell kit read everything from `UiStyle`; `Shell.make_box` and `UiStyle.line_px` are gone.
2. **Title (4.1)** and **level select (4.2)**, as described in their "As built" notes; all five worlds fit 1280×720.
3. **Board and HUD (4.3)**: the rail and board plate in the Synth Console look (chamfered plate with column / row ticks, sockets, LED wave pips, keycaps). The turn banner sits below the board when there is room, else above it, else on the edge row with fewer pieces; the end flash is a note plate centred on the board, wrapped to its width. *(History: the rail is gone since spec 15.34, and the flash no longer reads "SYSTEM BREACH" but the ending clauses of 15.20.)* The tutorial's mini board has a chamfered rim in the board's rim colour.
4. **Result screen (4.4 / 4.5)**: Summary / What went wrong tabs with LEDs, footer buttons, fits 720 px at font scale 1.0 and 2.0 and in high contrast.
5. **Settings (4.6)**: six tabs with LEDs, remembered for the session, Tab order through the open page, Ctrl+Tab (not on the web), footer key hint, fits 720 px.
6. The screen-reader text toast uses the `note` panel and the UI font.
7. Tests: `tests/unit/test_ui_style.gd` (tokens, contrast pairs, chrome accents vs the board in every vision mode, accent vs focus ring, control edges, fonts and rendered weights, type scale, glow, Theme variations, chamfer geometry), plus the smoke tests `tests/ui/test_menus_smoke.gd`, `test_result_tabs_smoke.gd` and `test_settings_tabs_smoke.gd`. Every unit and smoke test passes.

Left as it is (judged out of scope of the review):

- ~~The hint chip (`hint_overlay.gd`) can cover a source on the top row.~~ **Done (2026-11-17).** The board passes the overlay the cells that hold a piece or a wall, the cells the predicted paths cross (weighed half a piece) and its own screen area left of the HUD panel (`HintOverlay.set_board()`, and the keyboard cursor's cell through `set_cursor()`, so the chip moves off the cursor; called by `_tell_hint_board()` before every `show_plan()` and after every layout). `HintOverlay.choose_chip_rect()` (static, pure) tries above, below, left and right of the hinted cell (or BROAD region), then the top and bottom edges of the grid, then a scan of the area nearest the target, and takes the first spot that covers no piece and none of the hint's own marks (hinted cell, the cell its arrow points into, a move's start cell, the BROAD region and path, the SOLVED / LOST badge); with no free spot, the least covering one (marks weigh 4x). Screen-reader text is unchanged. Tests: `tests/unit/test_hint_chip_place.gd`, part 4 of `tests/ui/test_hint_smoke.gd` (every level's first hint at each tier, plus a hint under a top-row source on every level that has one) and part 5 (font scale 2.0 at 960×540 and 1024×576: the chip stays in its area and off the rail, its buttons on screen).
- ~~Several HUD widgets still set per-node overrides from the kits rather than `theme_type_variation`.~~ **Done (2026-11-17).** The HUD rail, its buttons, section titles, status line, readouts and the tutorial's step label take their look from the variations in 3.4 (`BUTTON_RAIL`, `BUTTON_PULSE(_COMPACT)`, `PANEL_RAIL(_COMPACT)`, `LABEL_STATUS(_ERROR)`, `LABEL_READOUT_*`, `LABEL_STEP`; `LABEL_SECTION` was removed with the rail's last section title), so high contrast, the colour-blind modes and the font scale reach them through the Theme. Board and particle colours (semantic) still come from `ThemePalette`; `restyle_tree()` stays for the widgets that draw themselves.
- ~~The 960×540 compact layout (question 11).~~ **Done (2026-11-17)**, see 7.1.

### 7.1 Compact layout (960×540 up to 1280×720; spec 15.16)

Main sets `Window.content_scale_size` to `UiStyle.content_base_size(window_px, screen_scale)`, with the window measured in points (pixels divided by `DisplayServer.screen_get_scale()`; re-fitted on `size_changed` and `dpi_changed`): 1280×720 scaled up on larger windows, the window itself at scale 1 between 960×540 and 1280×720, 960×540 scaled down below that. A sideways window taller than 16:9 (height ≥ 0.6 × width, `UiStyle.is_tall_landscape()`, spec 15.16 amendment 2026-11-22) keeps its real shape, scaled so its width is 960-1280 (1024×768 at scale 1, 1366×1024 at 1280×960); there the grid is centred left of the rail with 0.45 cell free around it, and the rail is as tall as its parts, centred, with no hollow band. A screen is compact when `UiStyle.is_compact(view)` (below 1280×720 in either direction); gaps come from `UiStyle.compact_or()` and the `COMPACT_*` constants. Touch targets stay at least 44 px and no text goes below `MIN_TEXT_PX` (12). Grid cells keep 44 px at every font scale: the compact rail does not grow with the font scale, and at 2.0 the HUD info block scrolls instead.

- **HUD:** `PANEL_RAIL_COMPACT`, the rail at least `COMPACT_RAIL_MIN` (400) wide and as narrow as the info needs, so 12×12 grids keep 44 px cells; the level name `HEADER_SMALL`, the score `LABEL_NUMERIC`; compact combos, gauge bars (10 px) and wave chips (13 px text, 22 px icons); the tray draws the tile beside its count with the shortcut keycap under the count, never over the tile (falls back to the tall tray when it does not fit); the timer becomes one 12 px line left of Pulse (`BUTTON_PULSE_COMPACT`), with a vertical fallback when "Skip" + timer do not fit; the mistakes toggle joins Rotate / Remove so the button row stays one row; the status line is one line, and takes a second when its text needs one and the info block still fits, cut with "…" past that, with its full text in the tooltip and the accessible name; a focused mistakes toggle keeps the focus when it moves between rows. The info block needs no scrolling on any level at font scale 1.0.
- **Board:** margin `COMPACT_BOARD_MARGIN` (6). The hint chip stays inside the board's area left of the rail: it lays out on one row, else puts its buttons on a second row, else stacks them (`HintOverlay.chip_layout()`).
- **Tutorial:** when the panel would not fit, compact spacing (margins 6, gaps 6, Next 44 px, picture at least 72 px); then the panel may cover the HUD for width; at large font scales the title line is dropped and the words wrap to two lines. The bottom stays 4 px inside the window.
- **Title:** smaller frame margins and column gap; the title's type shrinks and the pitch wraps narrower so the panel stays inside the window's width at any font scale. At large font scales the fit tiers of 4.1 apply; 960×540 fits without scrolling at every font scale up to 2.0 (the last tier puts Level select, Settings and Quit in one row), so no scroll region is needed. **Level select:** smaller margins, long names end in "…" (full name in tooltip and accessible name); the list scrolls. **Settings:** fits as at 1280×720 (Controls scrolls). **Result:** page margins 16 / 12, columns 16 apart, heading at the title step, no Ctrl+Tab hint; at large font scales the outcome column narrows (down to 220 px), the heading's type shrinks until its longest word fits, and, if still needed, the tabs cut their names with "…". The [label, value] grids wrap their labels before they break a word or number.
- **Tests:** `test_hud_layout_smoke.gd` (every level, every wave at 960×540, font scale 2.0, every tutorial step at font scale 1.0 and 2.0), `test_menus_smoke.gd`, `test_settings_tabs_smoke.gd` and `test_result_tabs_smoke.gd` (a 960×540 pass each), and unit tests for the helpers in `test_ui_style.gd`.


### 7.2 Portrait (a phone or tablet held upright; spec 15.25)

Upright (height at least 1.15 × width, until width ≥ height) the window is laid out at its own width in points: 360 to 600 wide at scale 1, scaled down to at least 360×560; a tablet wider than 600 at its real width with the scale capped at 1.15 (spec 15.25 amendment 2026-11-22: 768×1024 at 668×890, 1024×1366 at 890×1188), where the tray and the edit row share a line and the grid keeps 0.45 cell free beside it. 1 logical px is 1 CSS px, so 44 px targets and 12 px text are real sizes on the phone. `UiStyle.is_compact()` is true, so the compact gaps of 7.1 apply. Test sizes: 390×664 (an iPhone page in Safari), 360×560 (the floor), 430×740; tablets 768×1024, 820×1180, 834×1194, 1024×1366 and the edges 601×900, 700×1000.

```
┌────────────────────────────┐
│ Level 10: …   ★★☆ 120  [flag]│  InfoStrip: level, score, language
│ WAVE 2 of 5 ●●○○○   0:41    │  wave readout + timer
│ ▕═══════◆════▏              │  thin gauge (levels 7+)
├────────────────────────────┤
│           BOARD            │  full width, square cells (24 px floor)
├────────────────────────────┤
│ status line (2 lines max)  │  ControlPanel
│ tray                       │
│ Rotate  Remove  rewind     │
│ Hint Restart Menu Settings  [ PULSE ] │
└────────────────────────────┘
```

- **Board and HUD:** the info strip scrolls inside itself; the board narrows before anything scrolls as a page, and only at font scales above 1.0 does the board screen scroll as one page. Pulse is the largest control, bottom right (bottom left in right to left); the board is never mirrored. The gauge is a thin bar with the diamond and the arrow. Dialogs and popups are at most `view.x − 32` wide; the HUD language popup opens above its flag when there is no room below.
- **Tutorial:** it may cover the strip and the control panel; at the densest step (large text upright) its buttons drop their keycaps, the pips shrink to 44 px and a step without a demo gets a name tag 1.5 text lines tall instead of 2.1.
- **Title:** the menu is `min(360, room)` wide; the browser note's button goes under its text; the language bar fits with six 44 px flags; the title measures its wrapped texts at their new width, and the stars line wraps when it would be wider than the menu.
- **Level select:** as many card columns as fit. **Settings:** side margins 16, a row's control under its text, the tab bar in two lines, confirmations stacked. **Result:** the outcome on top, the tabs under it, the main button full width.
- **Keyboard:** every wrapped row moves by visual line with Up / Down (`Main.link_lines()`), Left / Right along the line, mirrored in right to left.
- **Turning the device:** the screen reopens in the other form (Main's reload on flip), the game state kept, the focus on the screen's default control; a toolbar slide only re-fits.
- **Tests:** the portrait passes of the smoke tests, `screens/shots.gd -- --size` at each test size (with `--touch` and `--lang he`), and `tests/ui/test_rotation_smoke.gd`.

---

## 8. Open questions for the owner

Answered by the owner (2026-11-17):

1. **Direction:** C "Synth Console".
2. **Font:** Space Grotesk (UI) + JetBrains Mono (numbers, keycaps), on every screen including the web; no `SystemFont` fallback. Download cost measured: 324 KB.
6. **Result screen:** two tabs, "Summary" and "What went wrong", fitting 720 px (4.4–4.5).
7. **Settings:** one tab per category, fitting 1280×720, Ctrl+Tab and arrow keys, screen-reader names (4.6).
8. **HUD buttons:** keep both Menu and Settings (4.3).

Decided by the implementer (see 3.0; the owner may overrule):

3. **Accent colour:** violet #b17cff with a lime signal #a8f04a, both far from every operator and particle hue; under protanopia and deuteranopia a leaf-green accent #88d070 and a pale lime signal #ddff99. Pulse and "good" use the signal lime, "warn" is orchid #f0a6ff (amber #c86818 / magenta #e818f0 in the colour-blind modes), stars are pale gold #fff1c2 (3.0, call 1).
12. **Reduced motion:** no glow and no scanlines at all (3.0, call 2), rather than a held glow.
4. **High-contrast primary button:** white fill, black text; the focus ring stays yellow #ffe14d, so the ring-swap special case is gone.
11. **Smaller screens:** yes, compact rules (spec 15.16, section 7.1). Stretching 1280×720 down to 960×540 shrinks every target to 33 px and 12 px text to 9 px, below the accessibility floor; the compact layout keeps 44 px targets and 12 px text instead. Below 960×540 the 960×540 layout is scaled down.

Still open:

5. **Status strip under the board:** *(Settled by spec 15.34: there is no rail or strip; `BoardLayout` places every HUD part.)* acceptable that the grid shrinks from 57 to 54 px cells on 12×12 levels to make room, or should the status stay in the rail (and the rail scroll on the largest levels)?
9. **Section titles:** *(Settled: the HUD section titles were removed with `LABEL_SECTION`.)* drop the all-caps HUD section titles for sentence case (proposed)?
10. **Light theme:** is a light mode wanted at all, now or later?

## 9. Amendment 2026-11-20: "Dark Stage" replaces "Synth Console"

Full design: `docs/superpowers/specs/2026-11-20-game-look-design.md`; ruling: design spec 15.26. The owner chose to bring the landing page's dark stage into the game: glass pills that fill with light, auras on the board's actors, a floor reflection, grain, no bordered boxes. It is built in three phases, the board first, then the HUD and backdrop, then the menus. Until a phase lands, the screens it covers keep the Synth Console look described above.

**Status:** Phase 1 (the board) landed 2026-11-20 (version 0.26.0): glass cells and pills, auras lit only when an operator acts, Emitter halos, Observer rings and fills, particle light cores and Excited trails, softened effects with no red and no shake, the always-shown stage backdrop and the floor reflection (`StageLight`, `LightTextures`; the reflection is now the stage shader's `u_reflect`, look port T3). Its tokens are in 3.1 under "Dark Stage tokens"; no existing token changed. The phone frame-rate check is pending. Phase 2 (the HUD) has landed in part: every HUD button is a glass pill and there is no side panel, while the gauge colours, banner, flash, dialogs and tutorial stage keep Synth Console. Phase 3 (menus) has landed for the creator splash and the title; level select, Settings and the result screen keep Synth Console, so the bullets below still describe them.

What changes in this document as each phase lands:

- **3.1 Colour**: new tokens `board.bg`, `surface.glass`, `glass.highlight`, `light.solus`; `accent`, `action.primary` and `action.pulse` move from violet and lime to one warm filled-pill colour; `gauge.order` and `gauge.chaos` move from blue and red to warm and violet (no red alarm); `text.primary` and `bg.base` take the landing page's ink and base. Every rule of 5.1 and the ΔE / hue rules of `test_ui_style.gd` still apply; the values that pass are recorded here.
- **3.3 Motion**: every light rises and falls over at least 0.5 s (`LIGHT_EASE_MIN`). Scanlines are removed; static grain takes their place, under the same rule (off in high contrast and under reduced motion), and so does the floor reflection.
- **3.4 Widget variations / boxes**: buttons, tabs, cards and panels are drawn by `GlassPillBox` (glass capsule or rounded rectangle, no chamfer); text that needs a backing gets a calm dark shade, not a bordered panel. `ChamferStyleBox` stays for keycaps. Edges that the 3:1 rule needs (tabs, cards, setting rows) keep `line.control`.
- **4.1-4.6 Screens**: layouts, focus order, tab rules and fit are unchanged; only how they are drawn.
- **5 Accessibility, 7.1 compact and 7.2 portrait**: unchanged. The reflection is not drawn upright.

Open question 10 (light theme) is answered for now: dark stage now, a warm "paper" look later as a "new day" change (story Phase 5), made by swapping tokens.
