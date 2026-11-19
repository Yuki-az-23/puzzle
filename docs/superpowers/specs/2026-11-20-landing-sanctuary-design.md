# Landing page: the sanctuary — design

The public test page (`docs/landing/index.html`, served at `/` by `deploy/site/`)
gets a new look and a new opening. The game is not changed by this design.

## Why

The owner sees Equilibrium as a model of their own emotional states. Today the
page is a plain black-and-white "Mono" page that explains rules. It should feel
like the first step into a living, hidden sanctuary: the visitor first *listens*,
and sees the music being thought inside a face, then meets the story, then the
rules. The owner gave a style frame and designer handoff (solarpunk sanctuary,
Guilt and Grief, Chaos and Order, the Solus) and references: a pointillist
landscape of coloured dots, a dark field of flowing dash strokes like rain on
the sea, a soft chrome figure with two ring eyes, and dark glass pill cards that
light up with their own effect (petals, fire, wind lines, sun rays).

## Decided by the owner

- The landing page first; the game keeps its look for now.
- The story sits **beside** the rules: a short "The world" section. Nothing is
  renamed. The **Order** entity is the Basis end of the gauge, the **Chaos**
  entity is the Overlord end.
- The sound section ("Listen first") moves to the **top** and becomes a **face**:
  its buttons are the eyes, the space above them is the inside of the head,
  where the music is shown as strokes flowing freely like storm, sea and rain.
- The glowing pill cards are **the four operators**.

## Goals

- The opening is the face player, with the title and Play now / Sign up.
- One look across the page: night sanctuary, dark glass panels, glowing
  cyan (Guilt) and amber (Grief), violet crystal (Chaos), bronze lattice (Order),
  moss and water accents.
- Every rule on the page stays true to the build (square grid, Basis/Overlord,
  Kin/Tide/Echo/Prism, 25 levels).

## Non-goals

- No change to the game, its names, its grid or its languages.
- No change to sign-up, the API calls, the Play link or the privacy promises.
- No change to the music itself (the synthesis code stays; only a listener is
  added).

## Anti-goals (a failure even if it works)

- Anything that flashes, strobes or jumps in brightness (the game's rule:
  safety for photosensitive and trauma-affected players comes first).
- Text set on top of moving scenery, or text below 4.5:1 contrast.
- A copy of a reference: the chrome figure's outline, the names "Breeze / Bloom /
  Ember / Solar", another product's look, or any brand logo (Godot, browsers).
- Hexagonal tiles: the game's grid is square.
- A page that is heavy or hot on a phone.

## Approaches

- **Drawn in code (chosen, my call from the references, which are all
  particles, flow lines and glow).** A 2D canvas for the face's stroke field,
  inline SVG for the face, vines, icons and gauge, CSS for panels and glow.
  Light, sharp at every size, can follow reduced motion, and the strokes can
  react to the real music.
- Painted image: richest, but no one can paint it here, the given frame cannot
  be used (hex tiles, logos), heavy on phones, mute to screen readers. Dropped.
- WebGL shader field: smoother at huge counts, but more code, a context that
  phones may lose, and nothing the 2D canvas cannot do at our counts. Dropped.

## The page, top to bottom

1. **Opening.** Title "Equilibrium", subtitle, then the face (below), then
   "Play now in your browser" and its note. The fixed bar (Play now / Sign up)
   stays. The rings drawing is removed (the face replaces it). The "Read the
   page: Top to bottom / Bottom to top" control stays.
2. **The world** (new). A short story, then a flow strip:
   Place operators → Fire the pulse → Keep the balance → Protect the Solus.
   Draft text, for the owner to edit:
   > Somewhere out of reach lies a hidden sanctuary. Two keepers live there:
   > Guilt, cool and blue, and Grief, warm and amber. They are not enemies.
   > Together they keep it in balance. Two forces want its light, the Solus,
   > the energy of human feeling. Order is rigid bronze geometry: if it wins,
   > everything stops still. Chaos is jagged violet crystal: if it wins,
   > everything breaks apart. You place the operators that let Guilt and Grief
   > hold the middle.
   Under it, one honest line (my call): "This is the story behind the game.
   The current build does not tell it yet." The footer's line naming the
   current build's names stays.
   Small drawn figures: a cyan and an amber presence; a bronze lattice; a violet
   crystal.
3. **How it works** — the five rule lines as today; then **the operators** as
   four pills (below); then **the gauge**: Basis (bronze, Order) — Equilibrium
   (cyan and amber meeting) — Overlord (violet, Chaos), with today's sentence.
4. **Join the test list** — the form as today, restyled.
5. **What you get, what I ask** — as today.
6. **Privacy** — the words exactly as today.
7. **Footer** — as today, minus the old names line if it repeats the rules.

## The face (the sound player)

```
        ╭──────────────────────────╮
        │  strokes: the music      │  forehead window (canvas)
        │  inside, rain on a sea   │
        │     ( ▶ )      ( ↺ )     │  eyes: Listen/Stop, Restart
        │      ────────○───        │  mouth: the volume slider
        ╰──────────────────────────╯
          status line, "Now: C major, violet noise"
```

- **Shape:** a soft rounded head of dark glass with a faint rim light; our own
  outline. On a phone it fills the width (16 px gutter), keeps its proportions.
- **Asleep** (before the first press, and after Stop): eyes are short closed
  lines, strokes hang still and dim. The page's promise stays: sound starts
  only when asked.
- **Awake:** eyes open into glowing rings (left shows Stop, right Restart);
  strokes flow. The glow eases in over about a second, never a jump.
- **Music to strokes** (an `AnalyserNode` on the master output; the music code
  is otherwise untouched):
  - loudness of the low band → the swell (wave height of the flow);
  - middle band → current speed;
  - high band → how many bright drops/sparkles show;
  - C major vs F major → the flow's direction turns slowly between two angles
    as the existing crossfade moves;
  - noise colour → stroke texture: pink = longer soft rain strokes, white =
    short bright spray dots, violet = fine mist;
  - volume → overall strength of the current;
  - colours: cyan (Guilt) and amber (Grief) currents that meet and mix.
- **Accessible:** the eyes are real `<button>`s with names "Listen" / "Stop"
  and "Restart"; the mouth is the real range input labelled "Volume"; the face is
  a group named "Sound player"; the canvas is `aria-hidden`. The status lines
  stay as live text. Focus rings sit around the eye rings and the mouth.
- **iPhone on silent** (follows the owner's earlier ruling for the game, spec
  15.24): before the AudioContext is made, set
  `navigator.audioSession.type = "playback"` when it exists, in try/catch.
- **Reduced motion:** strokes do not move; the colours shift slowly with the
  music; no glow pulse.
- **Cost:** stroke count capped (about 1500 on a computer, 600 on a phone),
  pixel ratio capped at 2, drawing stops while the face is off screen or the tab
  is hidden.
- The text "A sketch of the game's calm music…" stays near the face, shortened
  to what is still true ("The shapes move only while it plays" stays true).

## The operator pills

Four dark glass pills (rounded tall cards), each with a line icon of our own,
the name with its sign, two small words, and today's rule sentence below or on
the back. When pointed at, focused or tapped, the pill lights up with its own
effect:

| Operator | Two words | Effect |
|---|---|---|
| Kin [+] | merge · gather | drops pulling together into one |
| Tide [-] | refine · clear | water drawing back, leaving the large drops |
| Echo [*] | split · copy | ripples spreading into copies |
| Prism [/] | split · shift | light breaking into two colours |

Four in a row on a computer, two by two on a phone. Effects are slow glows and
drifting shapes, never flashes; under reduced motion only a steady glow. The
effect never hides the text. The pills are focusable (a `button` or a
`tabindex="0"` with a name made of the name and the sentence).

## Look

- **Dark only** (my call: every reference is dark and glow needs it).
  `color-scheme: dark`. Tokens on `:root`, for example: ground deep night green
  `#0b1411`, panel glass `rgba(20,34,29,.72)` over solid `#13211c`, text
  `#eef2ea`, muted `#b7c2b8`, Guilt cyan `#5fd4e0`, Grief amber `#f0b45a`, Chaos
  violet `#a77bf0`, Order bronze `#c9a063`, moss `#2f5a3f`. The builder adjusts
  values so every text pair passes 4.5:1 and every edge 3:1, on the solid
  panel colour.
- **Type:** Space Grotesk for headings and text, JetBrains Mono for small labels
  and numbers (the game's own fonts), from Google Fonts; Silkscreen is dropped.
- **Scenery:** thin vine strokes along some panel edges, water lines between
  sections, a faint grain over the ground. Restrained; never behind text.

## Constraints

- Only `docs/landing/index.html` changes (and `deploy/site` only if a test or
  the build script must follow). The page stays one file with inline CSS/JS; the
  Worker's Content-Security-Policy for `/` must still allow it.
- Privacy text, sign-up behaviour, the Play link and the fixed bar unchanged.
- Works at 360 px wide, keyboard only, with a screen reader, in Safari on iPhone.
- `cd deploy/site && npm test` passes; `build-site.sh` passes its checks.

- The claude.ai artifact copy of the page is no longer the target (my call):
  its `window.claude` sign-up path is kept as it is and must not break, but the
  design is made for the site only, so dark only is fine.
- References (style frame, dot landscape, dash field, chrome figure, glowing
  pills, and a screenshot of today's sound section) are in
  `.superpowers/landing/refs/` in the main checkout (git-ignored; not committed): 9 = style frame, 10 = today's sound section,
  11 = dot landscape, 12 = chrome figure, 13 = dash field, 14-17 = pills.
  Take the feel; never trace an outline or reuse a name.

## Left to the builder

Exact curves, stroke physics, icon drawings, effect timings, the final colour
values (within the contrast rules), and the face's exact outline.

## Delivery

Its own branch from `master` (in a separate worktree, because this checkout
is busy with the portrait build). Deployed with the next site deploy, after
review, checked live at phone and computer widths.
