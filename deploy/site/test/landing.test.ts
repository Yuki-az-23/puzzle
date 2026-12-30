// Static checks of the landing page (docs/landing/index.html) after the owner
// review of 2026-11-20: the page order, the face that is the sound player,
// the four operator pills, the Play link in the opening, the folded reading
// sections, the lean
// copy, the closed sign-up with its one removal button, the look's tokens and
// contrast, the one inline script the build hashes, and the privacy text,
// which must stay word for word. Behaviour is checked in a real browser;
// these only read the file.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { expect, test } from "vitest";

const PAGE_PATH = fileURLToPath(new URL("../../../docs/landing/index.html", import.meta.url));
let cached: string | null = null;

/** The page's text. */
export function page(): string {
  if (cached === null) cached = readFileSync(PAGE_PATH, "utf8");
  return cached;
}

/** The text of the page's inline script. */
export function script(): string {
  const m = /<script\b[^>]*>([\s\S]*?)<\/script\s*>/i.exec(page());
  return m ? m[1] : "";
}

/** The script without its comments (and without the shaders' own): what runs. */
export function code(): string {
  return script().replace(/\/\*[\s\S]*?\*\//g, "").replace(/\/\/.*$/gm, "");
}

/** The page without its script and its style sheet: the markup people get. */
export function markup(): string {
  return page().replace(/<script\b[\s\S]*?<\/script\s*>/gi, "").replace(/<style\b[\s\S]*?<\/style\s*>/gi, "");
}

function readFixture(name: string): string {
  return readFileSync(fileURLToPath(new URL(`./fixtures/${name}`, import.meta.url)), "utf8").trim();
}

/** The `--name: value` pairs of the first bare `:root { … }` block. */
export function rootTokens(): Record<string, string> {
  const block = page().match(/(?:^|[\s}]):root\s*{([^}]*)}/);
  if (!block) return {};
  const out: Record<string, string> = {};
  for (const m of block[1].matchAll(/(--[\w-]+)\s*:\s*([^;]+);/g)) out[m[1]] = m[2].trim();
  return out;
}

function tok(name: string): string {
  const value = rootTokens()[name];
  if (!/^#[0-9a-f]{6}$/i.test(value ?? "")) throw new Error(`${name} must be #rrggbb, is ${value}`);
  return value;
}

function luminance(hex: string): number {
  const ch = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  const lin = ch.map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2];
}

/** WCAG contrast ratio of two `#rrggbb` colours. */
export function contrast(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

function decode(text: string): string {
  return text.replace(/&gt;/g, ">").replace(/&lt;/g, "<").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&");
}

/** Inner HTML of the element with this id ("" when there is none). */
export function innerHtml(id: string): string {
  const html = markup();
  const open = new RegExp(`<([a-z][a-z0-9]*)\\b[^>]*\\sid="${id}"[^>]*>`, "i").exec(html);
  if (!open) return "";
  const tag = open[1].toLowerCase();
  const scan = new RegExp(`<(/?)${tag}\\b[^>]*>`, "gi");
  scan.lastIndex = open.index + open[0].length;
  let depth = 1;
  let end = html.length;
  for (let m = scan.exec(html); m; m = scan.exec(html)) {
    depth += m[1] ? -1 : 1;
    if (depth === 0) { end = m.index; break; }
  }
  return html.slice(open.index + open[0].length, end);
}

/** Inner text of the element with this id: tags stripped, whitespace collapsed. */
export function sectionText(id: string): string {
  return decode(innerHtml(id).replace(/<[^>]*>/g, " ")).replace(/\s+/g, " ").trim();
}

/** The same, but a tag inside a sentence (<b>, <span>) leaves no gap. */
export function sentenceText(id: string): string {
  const html = innerHtml(id).replace(/<svg\b[\s\S]*?<\/svg>/gi, " ").replace(/<\/?(?:b|span|i|em|strong)\b[^>]*>/gi, "");
  return decode(html.replace(/<[^>]*>/g, " ")).replace(/\s+/g, " ").trim();
}

/** The opening tag of the element with this id. */
function openTag(id: string): string {
  const m = new RegExp(`<[a-z][a-z0-9]*\\b[^>]*\\sid="${id}"[^>]*>`, "i").exec(markup());
  return m ? m[0] : "";
}

// ---- the look ----

test("dark only, colours as tokens on :root", () => {
  expect(page()).toMatch(/:root\s*{[^}]*color-scheme:\s*dark/);
  expect(page()).not.toMatch(/prefers-color-scheme/);
  for (const t of ["bg", "ink", "mute", "dim", "guilt", "grief", "order", "chaos", "solus", "focus"]) {
    expect(rootTokens()).toHaveProperty(`--${t}`);
  }
});

test("text contrast on the ground", () => {
  const text = ["--ink", "--mute", "--dim", "--guilt-soft", "--grief-soft", "--order-soft", "--chaos-soft",
    "--kin-ink", "--tide-ink", "--echo-ink", "--prism-ink", "--bad"];
  for (const fg of text) expect(contrast(tok(fg), tok("--bg")), fg).toBeGreaterThanOrEqual(4.5);
  // the Play button: dark words on its light fill (its darkest stop is the amber end)
  expect(contrast(tok("--cta-ink"), "#f6bd6a")).toBeGreaterThanOrEqual(4.5);
});

test("edge, focus and graphic contrast on the ground", () => {
  for (const fg of ["--guilt", "--grief", "--order", "--chaos", "--solus", "--focus"]) {
    expect(contrast(tok(fg), tok("--bg")), fg).toBeGreaterThanOrEqual(3);
  }
  expect(page()).toMatch(/:focus-visible\s*{[^}]*outline:\s*3px solid var\(--focus\)/);
});

test("a focused pill's ring keeps its contrast inside the pill's own light", () => {
  // Focus makes a pill active, so the white ring would sit in the brightest
  // part of the aura. A band of the ground colour goes under and around it,
  // with the shader stage and with the CSS light that replaces it.
  const p = page();
  expect(p).toMatch(/\.pill:focus-visible\s*{[^}]*outline-offset:\s*6px;[^}]*box-shadow:[^;}]*0 0 0 12px var\(--bg\)/);
  expect(p).toMatch(/html:not\(\.gl\) \.pill\.on:focus-visible\s*{\s*box-shadow:\s*0 0 0 12px var\(--bg\)/);
});

test("small labels: nothing under 11 px, the face's legend at 12 px and above the dimmest grey", () => {
  const css = /<style\b[^>]*>([\s\S]*?)<\/style>/.exec(page())![1];
  const sizes = [...css.matchAll(/font(?:-size)?:\s*(?:(?:\d{3}|normal|bold)\s+)?(\d+(?:\.\d+)?)px/g)].map((m) => Number(m[1]));
  expect(sizes.length).toBeGreaterThan(10);
  for (const s of sizes) expect(s).toBeGreaterThanOrEqual(11);
  expect(css).toMatch(/\.legend\s*{[^}]*font:\s*500 12px[^}]*color:\s*var\(--mute\)/);
});

test("long text is read above the grain and the vignette", () => {
  const p = page();
  expect(p).toMatch(/\.grain\s*{[^}]*z-index:\s*60/);
  expect(p).toMatch(/\.vig\s*{[^}]*z-index:\s*59/);
  expect(p).toMatch(/\.text, footer\s*{\s*z-index:\s*61/);
  // main must not make a stacking context, or its sections cannot rise above the grain
  expect(p).not.toMatch(/(?:^|[\s}])main\s*{[^}]*z-index/);
});

test("forced colours: the eyes and the pills show without the canvases", () => {
  const block = /@media \(forced-colors: active\)\s*{([\s\S]*?)\n}/.exec(page())?.[1] ?? "";
  expect(block).toMatch(/\.eye\s*{\s*border:\s*1px solid ButtonText/);
  expect(block).toMatch(/\.eye svg\s*{\s*opacity:\s*1/);
  expect(block).toMatch(/\.pill\.on\s*{\s*border:[^}]*Highlight/);
});

test("fonts: one Google Fonts link, the two families", () => {
  expect(page().match(/<link\b/g)).toHaveLength(1);
  expect(page()).toMatch(/<link[^>]*href="https:\/\/fonts\.googleapis\.com\/css2\?[^"]*Space\+Grotesk[^"]*JetBrains\+Mono/);
  expect(page()).not.toContain("Silkscreen");
});

test("works from 360 px: 16 px gutters that respect the safe area, 44 px targets", () => {
  expect(rootTokens()["--gut-l"]).toBe("max(16px, env(safe-area-inset-left, 0px))");
  expect(rootTokens()["--gut-r"]).toBe("max(16px, env(safe-area-inset-right, 0px))");
  expect(rootTokens()["--tap"]).toBe("44px");
  expect(page()).toMatch(/\.eye\s*{[^}]*min-width:\s*var\(--tap\)/);
  expect(page()).toMatch(/\.mouth\s*{[^}]*height:\s*var\(--tap\)/);
  expect(page()).toMatch(/button\.quiet\s*{[^}]*min-height:\s*var\(--tap\)/);
  expect(page()).toMatch(/\.cta\s*{[^}]*min-height:\s*56px/);
  expect(page()).toMatch(/body\s*{[^}]*overflow-x:\s*hidden/);
});

// ---- the build's rules ----

test("one inline script, no inline handlers, nothing external", () => {
  expect(page().match(/<script/g)).toHaveLength(1);
  expect(page()).not.toMatch(/<script[^>]*\ssrc\s*=/i);
  expect(page()).not.toMatch(/\son[a-z]+=/i);
  expect(page()).not.toMatch(/<(?:iframe|object|embed|img)\b/i);
});

test("no reference names, no mock-up notes", () => {
  for (const n of ["Breeze", "Bloom", "Ember", "Solar"]) expect(page()).not.toMatch(new RegExp(n, "i"));
  expect(page()).not.toMatch(/mock/i);
  expect(page()).not.toMatch(/stand-in/i);
});

// ---- what was removed ----

test("no sign-up form and no sign-up script", () => {
  const p = page();
  expect(p).not.toMatch(/<form\b/i);
  for (const id of ["signup", "contact", "device", "signup-button", "signup-status", "t-reader", "join", "owner-count"]) {
    expect(p, id).not.toContain(`id="${id}"`);
  }
  expect(p).not.toMatch(/window\.claude|claude\.use/);
  expect(script()).not.toContain('"POST"');
  expect(p).not.toMatch(/Join the test list|Put me on the list|Sign up</);
});

test("no reading-order switch, no rings, no fixed bar", () => {
  const p = page();
  for (const id of ["order-down", "order-up", "order-label", "sections", "rings", "joinbar", "barspace"]) {
    expect(p, id).not.toContain(`id="${id}"`);
  }
  expect(p).not.toMatch(/Read the page|Top to bottom|Bottom to top/);
  expect(p).not.toMatch(/joinbar/);
  expect(script()).not.toMatch(/localStorage\.(?:get|set)Item\("order"/);
});

// ---- the page, top to bottom ----

test("order: face, operators, how it works, world, test, privacy, footer", () => {
  const p = markup();
  const at = ["hero", "ops", "how", "world", "test", "privacy"].map((id) => p.indexOf(`id="${id}"`));
  at.push(p.indexOf("<footer"));
  for (const i of at) expect(i).toBeGreaterThan(-1);
  expect([...at].sort((a, b) => a - b)).toEqual(at);
  expect(p.match(/<section\b/g)).toHaveLength(6);
});

test("the face opens the page with the title, the subtitle and the sound line", () => {
  const hero = innerHtml("hero");
  expect(hero).toMatch(/class="face"[^>]*role="group"[^>]*aria-label="Sound player"/);
  expect(hero).toMatch(/<h1[^>]*>Equilibrium<\/h1>/);
  expect(hero).toContain("Quantum Equilibrium State of Notion");
  expect(sentenceText("sound-line")).toBe(
    "This is the sound of the sanctuary. Guilt's cool current and Grief's warm one move through it. It starts only when you press.",
  );
  expect(markup().match(/<h1\b/g)).toHaveLength(1);
});

test("eyes and mouth are real, labelled controls inside the face", () => {
  const face = innerHtml("face");
  expect(face).toMatch(/<button[^>]*id="rest-toggle"[^>]*class="[^"]*\beye\b[^"]*"[^>]*type="button"/);
  expect(face).toMatch(/<button[^>]*id="rest-restart"[^>]*class="[^"]*\beye\b[^"]*"[^>]*type="button"/);
  expect(face).toMatch(/<input[^>]*id="rest-volume"[^>]*type="range"/);
  expect(face).toMatch(/<label[^>]*for="rest-volume"[^>]*>Volume<\/label>/);
  expect(sectionText("rest-toggle")).toBe("Listen");
  expect(sectionText("rest-restart")).toBe("Restart");
  expect(page().match(/id="rest-toggle"/g)).toHaveLength(1);
});

test("asleep, both eyes still show what they do", () => {
  // the left eye: "play" while the sound is off, "stop" while it is on
  expect(innerHtml("rest-toggle")).toMatch(/<svg class="i-play"[\s\S]*<svg class="i-stop"/);
  expect(innerHtml("rest-restart")).toMatch(/<svg\b/);
  const p = page();
  expect(p).toMatch(/\n\.eye svg\s*{[^}]*opacity:\s*0\.5/);
  expect(p).toMatch(/\n\.eye \.i-stop\s*{\s*opacity:\s*0;/);
  expect(p).toMatch(/\.face\.is-awake \.eye \.i-play\s*{\s*opacity:\s*0;/);
});

test("the status lines name the control, not only its place on the face", () => {
  const off = "Sound is off. Press Listen, the left eye.";
  expect(sectionText("rest-status")).toBe(off);
  const s = script();
  expect(s).toContain(`status.textContent = "${off}";`);
  expect(s).toContain('"Sound is on. It fades in slowly. Volume is the mouth."');
  expect(page()).not.toMatch(/Press the left eye|The mouth is the volume/);
});

test("Restart says that it puts the volume back", () => {
  const s = script();
  expect(s).toMatch(/volume\.value = 40;\s*showVolume\(\);/);
  expect(s).toContain('status.textContent = "Restarted at volume 40. It fades in slowly.";');
});

test("the player keeps its ids and its status lines", () => {
  expect(openTag("rest-status")).toMatch(/role="status"/);
  for (const id of ["rest-now", "rest-volume-num"]) expect(openTag(id)).not.toBe("");
  expect(sectionText("rest-status")).toMatch(/^Sound is off\./);
  for (const id of ["rest-toggle", "rest-restart", "rest-volume", "rest-volume-num", "rest-status", "rest-now"]) {
    expect(script(), id).toContain(`byId("${id}")`);
  }
});

test("every canvas is hidden from assistive technology", () => {
  const canvases = markup().match(/<canvas\b[^>]*>/g) ?? [];
  expect(canvases).toHaveLength(3);
  for (const c of canvases) expect(c).toContain('aria-hidden="true"');
  expect(markup()).toMatch(/<canvas[^>]*id="stage"/);
  expect(innerHtml("face")).toMatch(/<canvas[^>]*class="mind"[^>]*aria-hidden="true"/);
  expect(openTag("world-art")).toMatch(/role="img"[^>]*aria-label="[^"]{40,}"/);
});

// ---- the sound ----

test("the real music: limiter, the two banks, the three noise colours, volume, restart", () => {
  const s = script();
  for (const part of ["createDynamicsCompressor()", "C_MAJOR", "F_MAJOR", "MELODY_C", "MELODY_F", "WAVE_SECONDS",
    '["pink", "white", "violet"]', "function start()", "function stop()", "MAX_GAIN"]) {
    expect(s, part).toContain(part);
  }
  expect(s).toMatch(/master\.connect\(limiter\); limiter\.connect\(ctx\.destination\)/);
  expect(s).toMatch(/restart\.addEventListener\("click"/);
  expect(s).toMatch(/volume\.addEventListener\("input"/);
});

test("plays on a silent iPhone: playback session, guarded, before the AudioContext", () => {
  const s = script();
  const at = s.indexOf('audioSession.type = "playback"');
  expect(at).toBeGreaterThan(-1);
  expect(at).toBeLessThan(s.indexOf("new AC()"));
  expect(at).toBeGreaterThan(s.indexOf("function start()"));
  expect(s.slice(at - 200, at)).toMatch(/try\s*{\s*if \(navigator\.audioSession\)/);
  // stop() gives the session back, guarded the same way; nothing else touches it
  const back = s.indexOf('audioSession.type = "auto"');
  expect(back).toBeGreaterThan(s.indexOf("function stop()"));
  expect(back).toBeLessThan(s.indexOf("function showVolume()"));
  expect(s.slice(back - 200, back)).toMatch(/try\s*{\s*if \(navigator\.audioSession\)/);
  expect(s.match(/audioSession\.type/g)).toHaveLength(2);
});

test("a sound the device paused is said, and the left eye asks for it back", () => {
  const s = script();
  expect(s).toMatch(/own\.onstatechange = function/);
  expect(s).toContain('"Your device paused the sound. Press Listen, the left eye, to go on."');
  expect(s).toContain('"Sound is on again."');
  expect(s).toMatch(/ctx\.resume\(\)/);
  expect(s).toContain("if (ctx && held) { wake(); return; }");
});

test("an analyser on the master output drives the face", () => {
  const s = script();
  expect(s).toMatch(/createAnalyser\(\)/);
  expect(s).toMatch(/master\.connect\(analyser\)/);
  expect(s).toMatch(/getByteFrequencyData/);
  // low under 250 Hz, mid to 2000 Hz, high above
  expect(s).toMatch(/BAND_HZ = \[\d+, 250, 2000, \d+\]/);
  // the key turns the flow, the noise colour changes the stroke
  expect(s).toMatch(/music\.key = f;/);
  expect(s).toContain("COLOUR_STROKE");
});

// ---- motion ----

test("one animation loop, paused in hidden tabs and for parts off screen", () => {
  const s = script();
  const calls = s.match(/requestAnimationFrame\(([^)]*)\)/g) ?? [];
  expect(calls.length).toBeGreaterThan(0);
  for (const c of calls) expect(c).toBe("requestAnimationFrame(frame)");
  expect(s).toMatch(/visibilitychange/);
  expect(s).toMatch(/IntersectionObserver/);
  expect(s).toMatch(/doc\.hidden/);
  expect(s).not.toMatch(/setInterval\((?!tick, 250\))/);
  // the stage is not redrawn on scroll while neither the pills nor the face is near
  expect(s).toContain('win.addEventListener("scroll", function () { if (vis.near || vis.hero) { stageDirty = true; kick(); } }, { passive: true });');
  // coming back to the tab draws all three again
  expect(s).toContain("else { stageDirty = true; faceDirty = true; worldDirty = true;");
});

test("the shaders compile after the first paint and do not hold the page", () => {
  const s = code();
  // started from the first animation frame, never while the script first runs:
  // bootGL is defined once and handed to one timer, nothing else names it
  expect(s.match(/bootGL\b/g)).toHaveLength(2);
  expect(s).toContain("if (!booted) { booted = true; win.setTimeout(bootGL, 50); }");
  expect(s).toMatch(/function bootGL\(\)\s*{\s*if \(pills\.length === 4\) { initStage\(\); }\s*initFace\(\);\s*}/);
  expect(s.match(/\binitStage\(\)/g)).toHaveLength(3);
  expect(s).toContain('"webglcontextrestored", function () { if (booted) { initStage(); } }');
  // the status is read when the browser says the work is done
  expect(s).toContain('gl.getExtension("KHR_parallel_shader_compile")');
  expect(s).toContain("ext.COMPLETION_STATUS_KHR");
  expect(s).not.toContain("COMPILE_STATUS");
  expect(s).toMatch(/gl\.deleteShader\(v\); gl\.deleteShader\(f\);/);
  expect(s).toContain("gl.deleteProgram(pr)");
});

test("the stage canvas keeps its size while a phone's address bar moves", () => {
  expect(page()).toMatch(/#stage\s*{[^}]*height:\s*100%;\s*height:\s*100lvh;/);
});

test("pixel ratio capped at 2, still frames under reduced motion, a fallback without WebGL", () => {
  const s = script();
  expect(s).toMatch(/Math\.min\(win\.devicePixelRatio \|\| 1, 2\)/);
  expect(s.match(/devicePixelRatio/g)).toHaveLength(1);
  expect(s).toMatch(/\(prefers-reduced-motion: reduce\)/);
  expect(page()).toMatch(/@media \(prefers-reduced-motion: reduce\)\s*{[^}]*animation:\s*none !important/);
  expect(s).toContain("initFace2D()");
  expect(page()).toMatch(/html:not\(\.gl\) #stage\s*{\s*display:\s*none/);
  expect(page()).toMatch(/html:not\(\.gl\) \.pill\.on/);
});

// ---- the four operators ----

const OPERATORS = [
  { op: "kin", name: "Kin", sign: "[+]", words: "merge · gather", rule: "Merges particles of the same type that arrive together." },
  { op: "tide", name: "Tide", sign: "[-]", words: "refine · clear", rule: "Removes the smallest particles and refines the large ones." },
  { op: "echo", name: "Echo", sign: "[*]", words: "split · copy", rule: "Splits a particle into two or three copies of the same type that share its density." },
  { op: "prism", name: "Prism", sign: "[/]", words: "split · shift", rule: "Splits a particle into pieces of density 2 or 1. Every second piece changes to the next type." },
];

test("four pill buttons, one active, each with its words and its rule", () => {
  const ops = innerHtml("ops");
  const pills = ops.match(/<button\b[^>]*class="pill\b[^>]*>[\s\S]*?<\/button>/g) ?? [];
  expect(pills).toHaveLength(4);
  OPERATORS.forEach((o, i) => {
    const tag = /<button\b[^>]*>/.exec(pills[i])![0];
    expect(tag).toContain('type="button"');
    expect(tag).toContain(`data-op="${o.op}"`);
    expect(tag).toContain(`data-name="${o.name}"`);
    expect(tag).toContain(`data-sign="${o.sign}"`);
    expect(tag).toContain(`data-rule="${o.rule}"`);
    expect(tag).toContain(`aria-pressed="${i === 0 ? "true" : "false"}"`);
    expect(pills[i]).toContain(`<span class="name">${o.name}<span class="sr">`);
    expect(pills[i]).toContain(`<span class="words">${o.words}</span>`);
  });
  expect(ops.match(/aria-pressed="true"/g)).toHaveLength(1);
});

test("a pill's rule leaves no last word alone on a line", () => {
  // At 1280 wide "…that arrive / together." and "…the large / ones." stood
  // with one word on the second line. The browser balances the two lines.
  const rule = /\.rule-text\s*{([^}]*)}/.exec(page());
  expect(rule?.[1] ?? "").toMatch(/text-wrap:\s*balance/);
});

test("the active pill's rule is in a polite live region", () => {
  expect(openTag("rule")).toMatch(/aria-live="polite"/);
  expect(sectionText("rule")).toBe(`${OPERATORS[0].name} ${OPERATORS[0].sign} ${OPERATORS[0].rule}`);
  expect(script()).toMatch(/ruleText\.textContent = p\.getAttribute\("data-rule"\)/);
});

test("the live region is not written on page load", () => {
  // the markup already has Kin active with its rule; writing it again at
  // start would make some screen readers speak it over the page title
  const s = script();
  expect(s).toMatch(/var act = \[0, 0, 0, 0\], activeIdx = 0;/);
  expect(s).not.toMatch(/setActive\(0\b/);
  // written only after a change of pill, or when the active pill is pressed again
  expect(s.match(/writeRule\(i\)/g)).toHaveLength(3);
});

// ---- how it works ----

test("how it works: five lean rule lines and the gauge note", () => {
  const lines = (innerHtml("how").match(/<li>[\s\S]*?<\/li>/g) ?? []).map((li) => li.replace(/<[^>]*>/g, "").trim());
  expect(lines).toEqual([
    "Emitters send particles onto the grid in waves. Each has a type and a density, 1 to 9.",
    "Before each wave you place, turn, move or remove operators. You see what comes next.",
    "You fire the pulse by tapping an Observer, or with the Pulse button once it appears. From level 14 each wave has a countdown that fires it for you; Settings can make it longer or turn it off. The wave resolves step by step.",
    "Particles must reach Observers. Each Observer takes certain types and needs exactly its number: too few misses, and so does too many.",
    "From level 35 a chaos gauge moves with every choice. Fill the Observers and end in its middle band.",
  ]);
  expect(sectionText("gauge-note")).toBe(
    "Basis is all order: you lose. Overlord is all chaos: you lose. Hold Equilibrium to win. Operators in the right order form combos. Combos multiply the score, up to 5 times. The first 34 levels have no gauge.",
  );
  expect(innerHtml("how")).toMatch(/role="img" aria-label="Chaos gauge: Basis at the low end, Equilibrium in the middle, Overlord at the high end"/);
});

// ---- the world and the way in ----

test("the world: the story and the honesty line", () => {
  expect(sentenceText("world-copy")).toBe(
    "The world A sanctuary, behind closed eyes. Two currents move through it: Guilt, cool and still. Grief, warm and flowing. " +
      "Outside, weather. Frost settles. A storm passes. You hold the middle.",
  );
  expect(sectionText("world-honest")).toBe("This is the story behind the game. The current build does not tell it yet.");
  expect(innerHtml("world")).toContain('id="world-honest"');
});

test("the world's gauge has the lit middle band around its mark", () => {
  expect(page()).toMatch(/\.poles \.p-m::before\s*{[^}]*left:\s*28%;\s*right:\s*28%;[^}]*border-radius:\s*99px/);
});

test("the Play link sits in the opening, under the title (owner, 2026-12-02)", () => {
  const hero = innerHtml("hero");
  expect(hero).toMatch(/<a class="cta play-link"[^>]*href="https:\/\/equilibrium\.solorpunk\.com\/play\/"/);
  expect(sentenceText("play-hero")).toBe("Play now in your browser");
  expect(markup().match(/play-link/g)).toHaveLength(1);
  expect(innerHtml("world")).not.toMatch(/play-link|Play now|\/play\//);
  expect(markup().match(/Play now/g)).toHaveLength(1);
  // the title and Play come first in the page (keyboard and reading order); wide screens draw the face left
  expect(page()).toMatch(/@media \(min-width: 900px\) { \.face-col { order: -1; } }/);
  expect(page().indexOf('class="hero-copy"')).toBeLessThan(page().indexOf('class="face-col"'));
});

test("the reading sections start closed; the heading opens them", () => {
  for (const id of ["how", "test", "privacy"]) {
    const sec = innerHtml(id);
    expect(sec, id).toMatch(new RegExp(`<details class="fold" id="${id}-fold">\\s*<summary class="sec-head">`));
    expect(sec, id).not.toMatch(/<details[^>]*\sopen/);
    expect(sec, id).toMatch(new RegExp(`<h2 id="${id}-h">`));
  }
  const s = script();
  // a link to a section opens it, and so does the leave button being shown
  expect(s).toContain('var fold = id ? byId(id + "-fold") : null;');
  expect(s).toContain('win.addEventListener("hashchange", openFoldForHash);');
  expect(s).toMatch(/leave\.hidden = false;[\s\S]{0,120}byId\("privacy-fold"\)/);
});

test("the Play link follows the origin: same tab on the site, a new tab elsewhere", () => {
  const s = script();
  expect(s).toContain('host === "equilibrium.solorpunk.com" || host === "localhost" || host === "127.0.0.1"');
  expect(s).toContain('if (onSite) { a.setAttribute("href", "/play/"); return; }');
  expect(s).toContain('a.target = "_blank"');
  expect(s).toContain('a.rel = "noopener"');
  expect(s).toContain('" (opens in a new tab)"');
});

// ---- the test ----

test("the test section's lean lines", () => {
  const lines = (innerHtml("test-lines").match(/<li>[\s\S]*?<\/li>/g) ?? []).map((li) => li.replace(/<[^>]*>/g, "").trim());
  expect(lines).toEqual([
    "64 levels in your browser. Nothing to install.",
    "Keyboard, mouse or touch. Works with a screen reader.",
    "Reduced motion, high contrast, colour-blind modes, larger text.",
    "Not yet tested for photosensitivity. If flashing affects you, turn on Reduced motion first.",
    "One ask: tell me where you got stuck.",
  ]);
});

// ---- privacy ----

test("privacy text is the pinned text, word for word", () => expect(sectionText("privacy")).toBe(readFixture("privacy.txt")));

test("privacy: the sign-up is closed; how to leave, with and without the button; what the list still keeps", () => {
  const text = sectionText("privacy");
  expect(text).toContain(
    'This page no longer takes sign-ups. If you signed up before, the button "Take me off the test list" shows here, in the browser you signed up with, and removes your sign-up and the play data linked to it.',
  );
  // The button needs the key this browser kept. Without it (another device,
  // cleared site data) the earlier route still stands, in its earlier words.
  expect(sectionText("leave-other")).toBe(
    "If the button is not here, answer any message I send you. I will reply, or remove what you ask.",
  );
  // What earlier sign-ups still have on the server, as it was stated when they signed up.
  expect(sectionText("list-keeps")).toBe(
    "Until you leave, the list keeps what you wrote when you signed up: the contact, where you said you would play, " +
      "the three test boxes and the date. If you choose Detailed play data in the game in the browser you signed up with, " +
      "your sign-up also keeps the game's random tester id, so your play data is shown with your contact. Nothing else. " +
      "Only I read the list, and I use it only to tell you about test builds.",
  );
  // nothing that invites a new sign-up
  expect(text).not.toMatch(/The contact you write|Once you are on the list|This browser keeps one small key/);
});

test("the removal button: in Privacy, hidden until this browser has the key", () => {
  const privacy = innerHtml("privacy");
  expect(privacy).toMatch(/<button type="button" class="quiet" id="leave-list" hidden>Take me off the test list<\/button>/);
  expect(privacy).toMatch(/<p id="leave-status" role="status" tabindex="-1"><\/p>/);
  expect(markup().match(/Take me off the test list<\/button>/g)).toHaveLength(1);
  const s = script();
  expect(s).toContain('var TOKEN_KEY = "equilibrium.signup_token";');
  expect(s).toMatch(/if \(onSite && readToken\(\)\) {\s*leave\.hidden = false;/);
  expect(s).toMatch(/fetch\("\/api\/signup", {\s*method: method,\s*headers: { "Content-Type": "application\/json" },\s*body: JSON\.stringify\(body\),\s*credentials: "same-origin"/);
  expect(s).toContain('send("DELETE", { token: token })');
  expect(s.match(/fetch\(/g)).toHaveLength(1);
});

test("the removal button never says more than the page knows", () => {
  const s = script();
  // a missing key does not mean the sign-up is gone: the other route is named
  expect(s).toContain('gone("This browser has no key to remove you. To leave, answer any message I send you.", "bad")');
  expect(s).not.toMatch(/You are not on the list/);
  // every "answer any message" in the script has its sentence in the Privacy text
  expect(sectionText("privacy")).toContain("answer any message I send you");
  // a request that cannot even be made does not leave the line on "Removing…"
  expect(s).toMatch(/try\s*{\s*send\("DELETE", { token: token }\)[\s\S]*?}\s*catch \(e\) { busy = false; failed\(\); }/);
});

test("build-site.sh checks the game's consent text and the Privacy text against each other", () => {
  const sh = readFileSync(fileURLToPath(new URL("../scripts/build-site.sh", import.meta.url)), "utf8");
  // the game asks the age -> the page must say 16 and over and link the totals
  expect(sh).toContain('if grep -qF -- "Are you 16 or older?" "$REPO_DIR/src/ui/play_data_consent.gd"; then');
  expect(sh).toContain('grep -qF -- "The test is for players aged 16 and over" "$LANDING"');
  expect(sh).toContain('grep -qF -- "/api/public/totals.csv" "$LANDING"');
  expect(sh).toContain(
    "build-site: the game asks the age and names the published totals, but the Privacy text does not (docs/landing/index.html). Build with Task 10 of the action recording plan.",
  );
  // the page says 16 and over -> the game must ask it and know the terms
  expect(sh).toContain('require_game "src/ui/play_data_consent.gd" "Are you 16 or older?"');
  expect(sh).toContain('require_game "src/systems/play_report.gd" "TERMS_VERSION"');
  // both checks run before the export
  expect(sh.indexOf("Are you 16 or older?")).toBeLessThan(sh.indexOf("--export-release"));
});

// ---- privacy: action recording (spec 15.28, 4.5) ----

/** One `dd` per sentence group, as the page has them; text as sectionText gives it. */
const PRIVACY_SENTENCES = [
  // Detailed, with everything the action log and the context send
  "Detailed: the level counts and the same as Results only, plus what you placed on each wave, how many particles were collected, " +
    "the chaos after each wave, and where particles were lost. It also sends everything you do on the board in each try: every operator " +
    "you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not " +
    "accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show " +
    "or hide your mistakes, each time you open Settings, and each change of language or of upright or landscape, " +
    "in order, with the time of each to the half second and whether you used touch, a mouse or keys. And the game's language, upright " +
    "or landscape, whether the small layout is used, text size, whether the device is touch only, reduced motion, the timer setting, " +
    "whether the tutorial was opened, and how long you planned each wave and watched its replay. If you leave a level for the menu " +
    "before it ends, that try is sent too, marked incomplete. Closing the tab sends nothing.",
  // 16 and over
  "Age The test is for players aged 16 and over. When you choose Results only or Detailed, the game first asks \"Are you 16 or older?\", and it starts sharing at that level only after you answer Yes. " +
    "The answer stays on your device and is never sent. If you are younger you can play the whole game: only Off and Level counts only " +
    "can be chosen, and nothing is kept under an id. Until you answer, the game sends nothing under an id. If you answer No after you " +
    "shared Results only or Detailed, the game moves you to Level counts only and asks the server to delete everything this browser sent.",
  // 3 months, then the public totals
  "How long Everything kept under a random id (Results only and Detailed) is kept for 3 months and then deleted.",
  "Play shared at Detailed is also added to totals, up to a month before it is deleted: counts and sums per month, level, game build, " +
    "language, input kind and screen form, with no id and no time finer than the month. Results only play is never added to them, and " +
    "neither is anything sent before the game showed the text that says so. A group that fewer than 5 testers added to is merged into " +
    "a wider one or left out, so no row can be about one person. The totals are in the public domain (CC0), free for anyone to use, " +
    "with no conditions: totals.csv and totals.json . The JSON file describes each column.",
  // what the totals keep after a deletion
  "What was already added to the published totals cannot be taken out, because nothing in the totals says whose it was.",
  // who holds it, the purpose, the basis, where it is, the rights
  "Who holds it, and your rights The data is held by the Equilibrium playtest (solorpunk.com). Write to az@noit2.com.",
  "It is collected for one purpose: to see how players use the game, so that the game and its interface can be made better.",
  "The basis is your consent. You withdraw it in the game, in Settings > Progress: choose Off or a lower level, and use \"Delete my play data\".",
  "The play data is stored in the European Union (the Netherlands), on servers run for us by Railway. The site is delivered by Cloudflare.",
  "You can ask for a copy of your data, or for a correction, at the address above. You have the right to complain to a data protection authority.",
  // the closing line
  "No ads and no third-party tracking. The game records your play only if you choose it, as described above. The server sees your IP address",
];

test("privacy: 16 and over, 3 months, public totals, who holds it, the right to complain", () => {
  const text = sectionText("privacy");
  for (const sentence of PRIVACY_SENTENCES) expect(text, sentence.slice(0, 40)).toContain(sentence);
  expect(text).not.toContain("No ads and no tracking scripts.");
  // the earlier Detailed paragraph ended after "where particles were lost."; it is not kept as a second paragraph
  expect(text.match(/Detailed: the level counts/g)).toHaveLength(1);
});

// Each kind of the game's action log (src/systems/action_log.gd, KINDS), and
// the words of the Privacy page's Detailed paragraph that name it. A new kind
// in the game fails this test until the page names it too.
const ACTION_KIND_WORDS: Record<string, string> = {
  plan: "every pulse", // a wave's planning starts: the waves are already named by the pulses
  select: "every operator you pick",
  pick: "every operator you pick",
  clear: "let go of",
  place: "place,",
  move: "move,",
  rotate: "turn or remove",
  remove: "turn or remove",
  refuse: "every press the game does not accept",
  press: "every press on the board that does nothing",
  pulse: "every pulse",
  skip: "each replay you skip",
  hint: "hint, rewind",
  hint_close: "each hint you close",
  rewind: "rewind, restart",
  rewind_refuse: "every press the game does not accept",
  restart: "restart and tutorial step",
  tut_open: "tutorial step",
  tut_step: "tutorial step",
  tut_close: "tutorial step",
  marks: "each time you show or hide your mistakes",
  lang: "each change of language",
  flip: "of upright or landscape",
  leave: "each time you open Settings",
};

test("privacy: the Detailed paragraph names every kind of the game's action log", () => {
  const gd = readFileSync(fileURLToPath(new URL("../../../src/systems/action_log.gd", import.meta.url)), "utf8");
  const m = /const KINDS: Array\[String\] = \[([\s\S]*?)\]/.exec(gd);
  expect(m, "KINDS in action_log.gd").not.toBeNull();
  const kinds = [...m![1].matchAll(/"([a-z_]+)"/g)].map((k) => k[1]);
  expect(kinds.length).toBeGreaterThan(20);
  expect(Object.keys(ACTION_KIND_WORDS).sort()).toEqual([...kinds].sort());
  const detailed = sectionText("privacy").match(/Detailed: the level counts[^]*?Closing the tab sends nothing\./);
  expect(detailed).not.toBeNull();
  for (const kind of kinds) expect(detailed![0], kind).toContain(ACTION_KIND_WORDS[kind]);
  // leaving for the menu has its own sentence
  expect(detailed![0]).toContain("If you leave a level for the menu before it ends, that try is sent too");
});

test("privacy: the totals links point at /api/public/totals.csv and .json", () => {
  const privacy = innerHtml("privacy");
  const links = [...privacy.matchAll(/<a\b[^>]*href="([^"]*)"[^>]*>([^<]*)<\/a>/g)].map((m) => [m[1], m[2]]);
  // absolute, like the Play link: the page is also published away from the site (an artifact copy)
  expect(links).toEqual([
    ["https://equilibrium.solorpunk.com/api/public/totals.csv", "totals.csv"],
    ["https://equilibrium.solorpunk.com/api/public/totals.json", "totals.json"],
  ]);
});

test("privacy: no placeholder is left", () => {
  // The holder's name and the data location were supplied on 2026-11-20 (plan rulings),
  // the contact address on 2026-11-24.
  expect([...new Set(sectionText("privacy").match(/\[\[[^\]]*\]\]/g) ?? [])].sort()).toEqual([]);
  expect(sectionText("privacy")).toContain("Write to az@noit2.com.");
  expect(markup().replace(/<section[^>]*id="privacy"[\s\S]*?<\/section>/, "")).not.toMatch(/\[\[DATA /);
});

const PLACEHOLDER = /\[\[DATA (HOLDER|LOCATION)/; // the same pattern as the script's grep -E

test("build-site.sh refuses a page that still has a placeholder", () => {
  const sh = readFileSync(fileURLToPath(new URL("../scripts/build-site.sh", import.meta.url)), "utf8");
  expect(sh).toContain("grep -nE '\\[\\[DATA (HOLDER|LOCATION)' \"$LANDING\"");
  expect(sh).toContain("privacy text: [[...]] placeholders are not filled in");
  // the guard runs before the export
  expect(sh.indexOf("placeholders are not filled in")).toBeGreaterThan(-1);
  expect(sh.indexOf("placeholders are not filled in")).toBeLessThan(sh.indexOf("--export-release"));
  expect(PLACEHOLDER.test(page())).toBe(false); // every placeholder is filled in, so the guard passes
  expect(PLACEHOLDER.test(page() + "[[DATA HOLDER: x]]")).toBe(true); // and it would catch one again
  expect(page().includes("[[")).toBe(true); // the page's script keeps its own "[[" (the light falloff table)
});

test("build-site.sh gives the page a description and a link preview card", () => {
  const sh = readFileSync(fileURLToPath(new URL("../scripts/build-site.sh", import.meta.url)), "utf8");
  for (const tag of ["og:type", "og:title", "og:description", "og:url", "og:image", "og:image:alt"]) {
    expect(sh, tag).toContain(`<meta property="${tag}"`);
  }
  expect(sh).toContain('<meta name="twitter:card" content="summary">');
  expect(sh).toContain('<meta name="theme-color" content="#040405">');
  // the image is the icon the script itself copies to /favicon.png, as an absolute URL
  expect(sh).toContain('content="https://equilibrium.solorpunk.com/favicon.png"');
  expect(sh).toMatch(/cp "\$DIST\/play\/index\.icon\.png" "\$DIST\/favicon\.png"/);
});
