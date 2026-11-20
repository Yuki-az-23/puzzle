# Landing page: the sanctuary — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restyle `docs/landing/index.html` as a dark solarpunk sanctuary whose opening is a face-shaped sound player, add a "The world" story section, and show the four operators as glowing pills.

**Architecture:** The page stays one HTML body file with one inline `<style>` and one inline `<script>` (the build hashes exactly one script for its CSP). New visuals are inline SVG, CSS and one 2D `<canvas>` for the face's stroke field, fed by an `AnalyserNode` on the existing music's master gain. Static checks live in a new vitest file in `deploy/site/test/`; behaviour is checked in a real browser at the end.

**Tech Stack:** HTML, CSS, vanilla ES5-style JS (as the page uses today), Canvas 2D, Web Audio, vitest 5 (already in `deploy/site`).

**Spec:** `docs/superpowers/specs/2026-11-20-landing-sanctuary-design.md`. References: `.superpowers/landing/refs/` in the main checkout `/Users/alekseyzgeria/Development projects/Game/puzzle/` (git-ignored; 9 = style frame, 10 = today's sound section, 11 = dot landscape, 12 = chrome figure, 13 = dash field, 14-17 = glowing pills). Take the feel; never trace an outline or reuse a name.

## Global Constraints

- Work only in the worktree `/Users/alekseyzgeria/Development projects/Game/puzzle/.claude/worktrees/landing-sanctuary` (branch `landing-sanctuary`). Change only `docs/landing/index.html`, files under `deploy/site/test/`, and the docs named in Task 5. No game file changes.
- Exactly one inline `<script>`, no inline `on…=` handlers, no external script (`deploy/site/scripts/inline-script-hash.mjs` must still pass on the page).
- The privacy section's text stays word for word; the sign-up form, its ids, its script path (including the `window.claude` branch) and the Play links keep working.
- Dark only: `:root` sets `color-scheme: dark`; every colour is a `--token` on `:root`; no light-mode block.
- Tokens (start values; adjust only to pass contrast): `--ground #0b1411`, `--panel #13211c`, `--glass rgba(20,34,29,.72)`, `--text #eef2ea`, `--muted #b7c2b8`, `--guilt #5fd4e0`, `--grief #f0b45a`, `--chaos #a77bf0`, `--order #c9a063`, `--moss #2f5a3f`, `--line` (an edge colour of the builder's choice).
- Contrast: every text token ≥ 4.5:1 on `--panel` and on `--ground`; `--line`, `--guilt`, `--grief`, `--chaos`, `--order` ≥ 3:1 on `--panel` (edges, focus rings, graphics).
- Fonts: Space Grotesk (text and headings) and JetBrains Mono (labels, numbers) from one Google Fonts `<link>`; Silkscreen removed.
- Nothing flashes: no brightness change faster than 0.4 s from dark to bright; glow eases.
- `prefers-reduced-motion: reduce`: strokes and pill effects do not move; colours may shift slowly.
- Text never sits on moving scenery: text is on `--panel`/`--glass` surfaces or plain ground with no scenery behind it.
- No brand logos, no hex tiles, no names from the references ("Breeze", "Bloom", "Ember", "Solar"), no traced outlines.
- Layout works from 360 px wide with a 16 px gutter (`max(16px, env(safe-area-inset-left/right))`) and never scrolls sideways.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A visitor on an iPhone with the silent switch on presses Listen → sound plays (audioSession set before the AudioContext). Pinned in Task 2 (static check + browser check in Task 5).
2. Tab order on a keyboard: title → Play now → Listen eye → Restart eye → Volume mouth → … ; every eye and pill shows a visible focus ring. Pinned in Task 5's keyboard walk and Task 2's static check of names.
3. "Bottom to top" reading order still works after the sound section moved into the opening (the opening must not be reordered away or duplicated). Pinned in Task 2 step and Task 5 browser check.
4. A slow phone: the canvas stops drawing when the face is off screen or the tab is hidden. Pinned in Task 2 (static check for `IntersectionObserver` + `visibilitychange` on the canvas loop) and Task 5 (performance glance).
5. Reduced motion on: the face and pills are still usable and nothing moves. Pinned in Task 5 browser check with emulated reduced motion.

---

### Task 1: Look, tokens and the static test file

**Files:**
- Create: `deploy/site/test/landing.test.ts`, `deploy/site/test/fixtures/privacy.txt`
- Modify: `docs/landing/index.html` (the `<link>` fonts, the whole `<style>`, the rings drawing in `<header>` and its script part)

**Interfaces:**
- Produces: `landing.test.ts` helpers `page(): string` (the file text), `rootTokens(): Record<string,string>` (the `--name: value` pairs of the first bare `:root { … }` block), `contrast(a: string, b: string): number` (WCAG ratio of two `#rrggbb`), `sectionText(id: string): string` (inner text of the element with that id, tags stripped, whitespace collapsed). Later tasks add tests to this file with these helpers.
- Produces CSS classes later tasks use: `.panel` (solid `--panel` surface with `--line` edge), `.glass` (frosted surface), `.eyebrow`, `.vine` (decorative SVG edge, `aria-hidden`), `.water` (section divider, `aria-hidden`).

- [ ] **Step 1: Write the privacy fixture from master**

Run (from `deploy/site`): `npm ci`, then a one-off node script that reads `../../docs/landing/index.html` as it is now, takes the `<section class="col" id="privacy">…</section>` inner HTML, strips tags, decodes `&gt; &lt; &amp; &nbsp;`, collapses whitespace, trims, and writes `test/fixtures/privacy.txt`.

- [ ] **Step 2: Write the failing tests**

```ts
test("privacy text is unchanged", () => expect(sectionText("privacy")).toBe(readFixture("privacy.txt")));
test("dark only, tokens on :root", () => {
  expect(page()).toMatch(/:root\s*{[^}]*color-scheme:\s*dark/);
  expect(page()).not.toMatch(/prefers-color-scheme/);
  for (const t of ["ground","panel","text","muted","guilt","grief","chaos","order","moss","line"]) expect(rootTokens()).toHaveProperty(`--${t}`);
});
test("text contrast", () => { for (const fg of ["--text","--muted"]) for (const bg of ["--panel","--ground"]) expect(contrast(tok(fg), tok(bg))).toBeGreaterThanOrEqual(4.5); });
test("edge and graphic contrast", () => { for (const fg of ["--line","--guilt","--grief","--chaos","--order"]) expect(contrast(tok(fg), tok("--panel"))).toBeGreaterThanOrEqual(3); });
test("fonts", () => { expect(page()).toContain("Space+Grotesk"); expect(page()).toContain("JetBrains+Mono"); expect(page()).not.toContain("Silkscreen"); });
test("one inline script, no inline handlers", () => { expect(page().match(/<script/g)).toHaveLength(1); expect(page()).not.toMatch(/\son[a-z]+=/i); });
test("no rings drawing, no reference names", () => { expect(page()).not.toContain('id="rings"'); for (const n of ["Breeze","Bloom","Ember","Solar"]) expect(page()).not.toContain(n); });
```
(`tok(name)` = `rootTokens()[name]`, which must be `#rrggbb` for these tokens.)

- [ ] **Step 3: Run, expect failures** — `npx vitest run test/landing.test.ts`: privacy passes, the rest fail.

- [ ] **Step 4: Restyle** the page to the Look in the spec: tokens, dark only, Space Grotesk / JetBrains Mono, `.panel` / `.glass` surfaces for every text block, buttons and fields restyled (44 px targets kept; the fixed join bar kept), thin `.vine` SVG strokes on some panel edges and `.water` dividers between sections, a faint grain on the ground (CSS only, static). Remove the rings drawing and its script part (and its "Pause the rings" button). Keep every id the script uses for sign-up, Play links, the bar and the reading-order control.

- [ ] **Step 5: Run** `npx vitest run` (all site tests) → PASS; and `node scripts/inline-script-hash.mjs ../../docs/landing/index.html` prints a hash.

- [ ] **Step 6: Commit** `Landing: sanctuary look, tokens and static checks`.

### Task 2: The face — the sound player as the opening

**Files:**
- Modify: `docs/landing/index.html` (the "Listen first" `<section class="band">` moves into the opening `<header>`; its script part)
- Test: `deploy/site/test/landing.test.ts`

**Interfaces:**
- Consumes: Task 1's `.panel`, `.glass`, tokens, test helpers.
- Keeps ids: `rest-toggle`, `rest-restart`, `rest-volume`, `rest-volume-num`, `rest-status`, `rest-now`.
- Produces: `<div class="face" role="group" aria-label="Sound player">` containing `<canvas class="mind" aria-hidden="true">`, the two eye buttons (`.eye`), the mouth (the range input, `.mouth`); state attribute `data-awake="true|false"` on `.face`.

- [ ] **Step 1: Write the failing tests**

```ts
test("the face is in the opening, before the sections", () => {
  const p = page(); const face = p.indexOf('class="face"');
  expect(face).toBeGreaterThan(p.indexOf("<header")); expect(face).toBeLessThan(p.indexOf("</header>"));
  expect(p).toMatch(/class="face"[^>]*role="group"[^>]*aria-label="Sound player"/);
  expect(p).toMatch(/<canvas[^>]*class="mind"[^>]*aria-hidden="true"/);
});
test("eyes and mouth are real controls", () => {
  expect(page()).toMatch(/<button[^>]*id="rest-toggle"[^>]*class="[^"]*eye/);
  expect(page()).toMatch(/<button[^>]*id="rest-restart"[^>]*class="[^"]*eye/);
  expect(page()).toMatch(/<input[^>]*type="range"[^>]*id="rest-volume"|<input[^>]*id="rest-volume"[^>]*type="range"/);
  expect(page()).toContain(">Listen<");
});
test("plays on a silent iPhone, guarded, before the AudioContext", () => {
  const p = page(); const s = p.indexOf('audioSession.type = "playback"'); expect(s).toBeGreaterThan(-1);
  expect(s).toBeLessThan(p.indexOf("new AC()")); expect(p.slice(s - 200, s)).toMatch(/try\s*{/);
});
test("analyser on the master output", () => expect(page()).toMatch(/createAnalyser\(\)/));
test("drawing pauses off screen and in hidden tabs", () => { expect(page()).toMatch(/visibilitychange/); expect(page()).toMatch(/IntersectionObserver/); });
```

- [ ] **Step 2: Run, expect failures.**

- [ ] **Step 3: Build the face** per the spec's "The face" section:
  - Opening order inside `<header>`: title + subtitle, the face, the Play now block, the reading-order control. The old band section is removed from `#sections` (the reading order then reorders only `#sections`, never the opening).
  - Face: a soft rounded dark-glass head (inline SVG outline of our own) holding the canvas window (top), two round eye buttons, the volume range styled as a mouth; the status lines and a shortened description sit under the face on a panel.
  - Eyes: left `rest-toggle` reads "Listen" asleep and "Stop" awake (visually hidden text; the visible eye is a closed line asleep, a glowing ring with a ▶/■ mark awake); right `rest-restart` "Restart" (↺ mark). Focus rings visible around each eye and the mouth.
  - Asleep before the first press and after Stop (`data-awake="false"`): strokes drawn once, still and dim. Awake: glow eases in over ≥ 0.8 s.
  - `navigator.audioSession.type = "playback"` inside `try { } catch (e) { }` when `navigator.audioSession` exists, run in `start()` before `new AC()`.
  - One `AnalyserNode` (`fftSize` 512) fed from `master`; each frame read `getByteFrequencyData` into three bands (low: < 250 Hz, mid: 250–2000 Hz, high: > 2000 Hz), each smoothed to 0..1. Mapping: low → swell amplitude, mid → current speed, high → count of bright drops, the existing C/F crossfade position → flow angle (two angles about 35° apart, eased), noise colour → stroke texture (pink long soft strokes, white short bright dots, violet fine mist), volume → overall strength. Strokes are cyan (`--guilt`) and amber (`--grief`) currents that meet and mix.
  - Caps: at most 1500 strokes when the canvas is wider than 600 CSS px, else 600; `devicePixelRatio` capped at 2; the `requestAnimationFrame` loop stops while the face is off screen (`IntersectionObserver`) or `document.hidden` (`visibilitychange`), and while asleep after the strokes settle.
  - Reduced motion (`calm`, already in the script): strokes never move; their colours follow the music slowly.

- [ ] **Step 4: Run** `npx vitest run` → PASS; `node scripts/inline-script-hash.mjs ../../docs/landing/index.html` prints a hash.

- [ ] **Step 5: Commit** `Landing: the face sound player opens the page`.

### Task 3: The world

**Files:**
- Modify: `docs/landing/index.html` (a new section first in `#sections`)
- Test: `deploy/site/test/landing.test.ts`

- [ ] **Step 1: Write the failing tests**

```ts
test("the world comes first and says the build does not tell it yet", () => {
  const p = page(); const w = p.indexOf('id="world"');
  expect(w).toBeGreaterThan(p.indexOf('id="sections"')); expect(w).toBeLessThan(p.indexOf('id="join"'));
  const t = sectionText("world");
  for (const s of ["Guilt", "Grief", "Solus", "Order", "Chaos", "This is the story behind the game. The current build does not tell it yet."]) expect(t).toContain(s);
  for (const s of ["Place operators", "Fire the pulse", "Keep the balance", "Protect the Solus"]) expect(t).toContain(s);
});
```

- [ ] **Step 2: Run, expect failure.**

- [ ] **Step 3: Add** `<section class="col" id="world">` as the first child of `#sections`: eyebrow "The world", heading "The sanctuary", the story text exactly as in the spec's draft (the indented quote under "The world"), the honesty line above, the flow strip as an ordered list of the four steps with small arrows drawn in CSS/SVG, and four small decorative inline SVG figures (`aria-hidden="true"`): a cyan presence (Guilt), an amber presence (Grief), a bronze lattice (Order), a violet crystal (Chaos), each captioned by its name in text.

- [ ] **Step 4: Run** `npx vitest run` → PASS. **Step 5: Commit** `Landing: The world section`.

### Task 4: Operator pills and the gauge

**Files:**
- Modify: `docs/landing/index.html` (the "four operators" list and the gauge in the How it works section)
- Test: `deploy/site/test/landing.test.ts`

- [ ] **Step 1: Write the failing tests**

```ts
const OPS = [["Kin","+","merge · gather","Merges particles of the same kind that arrive together."],
  ["Tide","-","refine · clear","Removes the smallest particles and refines the large ones."],
  ["Echo","*","split · copy","Splits a particle into two or three copies of the same kind that share its density."],
  ["Prism","/","split · shift","Splits a particle into pieces of density 2 or 1. Every second piece changes to the next kind."]];
test("four operator pills with their words and today's rule", () => {
  const p = page(); expect(p.match(/class="pill[ "]/g)).toHaveLength(4);
  for (const [name, sign, words, rule] of OPS) { expect(p).toContain(name); expect(p).toContain(words); expect(p).toContain(rule); expect(p).toContain(`data-op="${name.toLowerCase()}"`); }
});
test("pills are focusable", () => { for (const m of page().match(/<[a-z]+[^>]*class="pill[^"]*"[^>]*>/g) ?? []) expect(m).toMatch(/tabindex="0"|^<button/); });
test("gauge names", () => { const p = page(); for (const s of ["Basis","Equilibrium","Overlord"]) expect(p).toContain(s); });
```

- [ ] **Step 2: Run, expect failures.**

- [ ] **Step 3: Build** the pills per the spec's table: dark glass tall rounded cards, `data-op` = `kin|tide|echo|prism`, a line icon of our own (inline SVG), the name with its sign, the two words in JetBrains Mono, the rule sentence. Each pill is `tabindex="0"` (or a `<button>`) whose accessible name is the name plus the sentence. On `:hover`, `:focus-visible` and a tap (a class toggled by the script) its own effect plays: Kin drops gather, Tide water draws back, Echo ripples copy, Prism light splits into two colours; slow (≥ 0.6 s ease), no flash, never covering text; under reduced motion only a steady glow. Four in a row from 760 px, two by two below. The gauge: Basis end in `--order` bronze labelled "Order", the middle "Equilibrium" where `--guilt` and `--grief` meet, Overlord end in `--chaos` violet labelled "Chaos"; keep today's sentence under it and its `role="img"` label, extended with the Order/Chaos words.

- [ ] **Step 4: Run** `npx vitest run` → PASS. **Step 5: Commit** `Landing: operator pills and the gauge`.

### Task 5: Browser check and docs

**Files:**
- Modify: `deploy/site/README.md` (one line on the look and the face), `CLAUDE.md` (the "Public test site" paragraph: one sentence that the landing page is the dark sanctuary with the face player and its static checks in `deploy/site/test/landing.test.ts`).

- [ ] **Step 1: Serve** the page: wrap `docs/landing/index.html` in the same skeleton `build-site.sh` writes (the `printf` block, with the hash from `inline-script-hash.mjs`) into a scratch folder and serve it with `python3 -m http.server` from that folder.
- [ ] **Step 2: Check in a browser** (the built-in browser pane), at 360x740, 390x844 and 1280x800, and record findings in the report:
  - no sideways scroll; the face fits; text readable on panels;
  - press Listen: status says sound is on, the eyes open, strokes move and change when the chord changes; Stop: they settle; Restart works; the mouth changes the volume;
  - keyboard: Tab order title link/Play now → Listen → Restart → Volume → … each with a visible focus ring; pills reachable and their effect shows on focus;
  - "Bottom to top" reverses the sections and the opening stays first;
  - with reduced motion emulated (`matchMedia` override or devtools emulation), nothing moves;
  - no console errors.
- [ ] **Step 3: Fix** what the check finds (with a test where a static check can pin it), rerun `npx vitest run` → PASS.
- [ ] **Step 4: Docs** as listed above. **Step 5: Commit** `Landing: browser check fixes and docs`.
