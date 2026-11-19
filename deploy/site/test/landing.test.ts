// Static checks of the landing page (docs/landing/index.html): the look's
// tokens and contrast, the fonts, the one inline script the build hashes, and
// the privacy text, which must stay word for word. Behaviour is checked in a
// real browser; these only read the file.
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

/** Inner text of the element with this id: tags stripped, whitespace collapsed. */
export function sectionText(id: string): string {
  const html = page();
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
  const inner = html.slice(open.index + open[0].length, end);
  return decode(inner.replace(/<[^>]*>/g, " ")).replace(/\s+/g, " ").trim();
}

test("privacy text is unchanged", () => expect(sectionText("privacy")).toBe(readFixture("privacy.txt")));

test("dark only, tokens on :root", () => {
  expect(page()).toMatch(/:root\s*{[^}]*color-scheme:\s*dark/);
  expect(page()).not.toMatch(/prefers-color-scheme/);
  for (const t of ["ground", "panel", "text", "muted", "guilt", "grief", "chaos", "order", "moss", "line"]) {
    expect(rootTokens()).toHaveProperty(`--${t}`);
  }
});

test("text contrast", () => {
  for (const fg of ["--text", "--muted"]) {
    for (const bg of ["--panel", "--ground"]) expect(contrast(tok(fg), tok(bg))).toBeGreaterThanOrEqual(4.5);
  }
});

test("edge and graphic contrast", () => {
  for (const fg of ["--line", "--guilt", "--grief", "--chaos", "--order"]) {
    expect(contrast(tok(fg), tok("--panel"))).toBeGreaterThanOrEqual(3);
  }
});

test("fonts", () => {
  expect(page()).toContain("Space+Grotesk");
  expect(page()).toContain("JetBrains+Mono");
  expect(page()).not.toContain("Silkscreen");
});

test("one inline script, no inline handlers", () => {
  expect(page().match(/<script/g)).toHaveLength(1);
  expect(page()).not.toMatch(/\son[a-z]+=/i);
});

test("no rings drawing, no reference names", () => {
  expect(page()).not.toContain('id="rings"');
  for (const n of ["Breeze", "Bloom", "Ember", "Solar"]) expect(page()).not.toContain(n);
});
