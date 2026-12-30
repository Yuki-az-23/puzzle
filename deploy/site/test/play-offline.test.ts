// The page a player sees when the game's start page cannot be fetched
// (src/play-offline.html), and the build step that puts it in place
// (scripts/offline-page.mjs, called by scripts/build-site.sh).
//
// The engine's own page said the game needs a connection "to run for the
// first time". This game never plays offline (src/play-sw.js stores nothing),
// so that sentence misled a player who had played before. The page is ours
// now, and the build writes its whole text into the service worker: a worker
// that fetched and stored the page could miss it once and keep an old one for
// good (test/play-sw.test.ts has that case).
//
// The helper runs here for real, on folders of its own (test/offline-build.ts).
// build-site.sh itself needs Godot, so its lines are read as text, as
// test/landing.test.ts does.
import { readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";
import { afterEach, describe, expect, it, vi } from "vitest";
import { ENGINE_PAGE, ENGINE_WORKER, folders, PAGE_FILE, PAGE_NAME, runHelper as run, SRC_DIR, WORKER_FILE, WORKER_NAME } from "./offline-build";

const path = (rel: string) => fileURLToPath(new URL(rel, import.meta.url));
const BUILD = path("../scripts/build-site.sh");
const PRESETS = path("../../../export_presets.cfg");

const PLACEHOLDER = "__OFFLINE_PAGE__";
const PAGE_LINE = `const OFFLINE_PAGE = '${PLACEHOLDER}';`;
/** The one line the build writes: the page as a string literal a browser reads the same in any encoding. */
const BUILT_LINE = /^const OFFLINE_PAGE = ("[\x20-\x7e]*");$/;

const page = () => readFileSync(PAGE_FILE, "utf8");
const worker = () => readFileSync(WORKER_FILE, "utf8");
const count = (text: string, part: string) => text.split(part).length - 1;
const elements = (html: string, tag: string) => [...html.matchAll(new RegExp(`<${tag}\\b[^>]*>([\\s\\S]*?)</${tag}\\s*>`, "gi"))];

/** What a reader gets from a piece of HTML: the text, with one space between parts. */
function words(html: string): string {
  return html
    .replace(/<(style|script)\b[\s\S]*?<\/\1\s*>/gi, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

describe("the offline page", () => {
  it("says what is known: the game cannot be reached, and it needs a connection each time it starts", () => {
    const body = /<body\b[^>]*>([\s\S]*)<\/body>/i.exec(page());
    expect(body).not.toBeNull();
    expect(words(body![1])).toBe(
      "Can't reach the game " +
        "Equilibrium needs an Internet connection each time it starts. " +
        "Check your connection, then press Reload. " +
        "Reload",
    );
    expect(elements(page(), "h1").map((m) => words(m[1]))).toEqual(["Can't reach the game"]);
    expect(elements(page(), "p").map((m) => words(m[1]))).toEqual([
      "Equilibrium needs an Internet connection each time it starts.",
      "Check your connection, then press Reload.",
    ]);
    // The worker shows this page whenever the start page cannot be fetched: the
    // phone may be online and the site out of reach. So it states neither that
    // the player is offline nor that there is no connection.
    expect(page()).not.toMatch(/you are offline/i);
    expect(page()).not.toMatch(/no connection/i);
    // the engine's sentence, which was false for a player who had played before
    expect(page()).not.toMatch(/first\s+time/i);
    expect(page()).not.toMatch(/this application/i);
  });

  it("is one small English page a screen reader can read", () => {
    const html = page();
    expect(html).toMatch(/^<!doctype html>\n<html lang="en">\n/);
    expect(html).toContain('<meta charset="utf-8">');
    expect(html).toContain('<meta name="viewport" content="width=device-width, initial-scale=1">');
    expect(elements(html, "title").map((m) => words(m[1]))).toEqual(["Can't reach the game · Equilibrium"]);
    for (const tag of ["h1", "main", "button", "style", "script", "title"]) {
      expect(elements(html, tag).length, tag).toBe(1);
    }
    // the heading and the button are inside the one landmark, the heading first
    const main = elements(html, "main")[0][1];
    expect(main.indexOf("<h1")).toBeGreaterThan(-1);
    expect(main.indexOf("<h1")).toBeLessThan(main.indexOf("<button"));
    // nothing hides the words from a screen reader
    expect(html).not.toMatch(/aria-hidden|\bhidden\b|display:\s*none|visibility:\s*hidden/i);
    expect(Buffer.byteLength(html, "utf8")).toBeLessThan(2500);
  });

  it("loads nothing from outside", () => {
    const html = page();
    expect(html).not.toMatch(/https?:/i);
    expect(html).not.toMatch(/\/\//); // no protocol-relative address, and so no // comment either
    expect(html).not.toMatch(/<(link|img|iframe|object|embed|video|audio|source|base|form)\b/i);
    expect(html).not.toMatch(/\b(src|href|action|srcset)\s*=/i);
    expect(html).not.toMatch(/url\(|@import|@font-face/i);
    expect(html).not.toMatch(/\bfetch\(|XMLHttpRequest|import\(/);
    expect(html.replace(/<script\b[\s\S]*?<\/script\s*>/gi, "")).not.toMatch(/\son[a-z]+\s*=/i);
    expect(elements(html, "script")[0][0]).toMatch(/^<script>/); // inline, no attribute
  });

  it("has a real button, large enough for a finger, with a focus ring", () => {
    const html = page();
    expect(html).toContain('<button type="button">Reload</button>');
    const css = elements(html, "style")[0][1];
    const rule = /(?:^|})\s*button\s*{([^}]*)}/.exec(css);
    expect(rule, "a rule for the button").not.toBeNull();
    const height = /min-height:\s*(\d+)px/.exec(rule![1]);
    expect(height, "the button's min-height in px").not.toBeNull();
    expect(Number(height![1])).toBeGreaterThanOrEqual(44);
    expect(css).toMatch(/button:focus-visible\s*{[^}]*outline:\s*\d+px solid/);
    expect(css).not.toMatch(/outline:\s*(none|0)\b/);
  });

  it("gives the button an edge that forced colours can draw", () => {
    // Windows contrast themes (forced-colors) paint over a background but
    // draw every border in a system colour, a transparent one too. A button
    // with no border is words alone there, with nothing to show it is pressed.
    const css = elements(page(), "style")[0][1];
    const rule = /(?:^|})\s*button\s*{([^}]*)}/.exec(css);
    expect(rule, "a rule for the button").not.toBeNull();
    const borders = [...rule![1].matchAll(/(?:^|;)\s*border(?:-(?:width|style))?:\s*([^;]*)/g)].map((m) => m[1].trim());
    expect(borders).toEqual(["2px solid transparent"]);
    const edge = /^(\d+)px solid\b/.exec(borders[0]);
    expect(Number(edge![1])).toBeGreaterThanOrEqual(1);
    // nowhere in the page is an edge taken away again
    expect(css).not.toMatch(/border(?:-(?:width|style))?:\s*(0|none)\b/);
    expect(css).not.toMatch(/forced-color-adjust/);
  });

  it("reloads the page when the button is pressed, and not before", () => {
    const clicks: (() => void)[] = [];
    const asked: string[] = [];
    const reload = vi.fn();
    const button = {
      addEventListener(type: string, run: () => void) {
        expect(type).toBe("click");
        clicks.push(run);
      },
    };
    const document = {
      querySelector(selector: string) {
        asked.push(selector);
        return button;
      },
    };
    const window = { location: { reload } };
    runInNewContext(elements(page(), "script")[0][1], { document, window, location: window.location });
    expect(asked).toEqual(["button"]);
    expect(clicks.length).toBe(1);
    expect(reload).not.toHaveBeenCalled();
    clicks[0]();
    expect(reload).toHaveBeenCalledTimes(1);
  });

  it("wears the two colours of the game's loading screen and no other", () => {
    const text = readFileSync(PRESETS, "utf8");
    const preset = text.slice(text.indexOf('name="Web"'));
    const head = /^html\/head_include="(.*)"$/m.exec(preset);
    expect(head).not.toBeNull();
    const GROUND = "#030304";
    const LIGHT = "#fff4e0";
    expect(head![1]).toContain(`html,body{background:${GROUND}}`);
    expect(head![1]).toContain(`background:${LIGHT}`);
    const css = elements(page(), "style")[0][1];
    expect([...new Set(css.match(/#[0-9a-f]{3,8}\b/gi))].sort()).toEqual([GROUND, LIGHT]);
    expect(css).toMatch(new RegExp(`html\\s*{[^}]*background:\\s*${GROUND};[^}]*color:\\s*${LIGHT};`));
    // a narrow column in the middle
    expect(css).toMatch(/main\s*{[^}]*max-width:\s*\d+rem;[^}]*margin:\s*0 auto;/);
  });
});

describe("the build puts the page in place", () => {
  const temp = folders();
  afterEach(() => temp.clean());
  const { playDir, srcDir } = temp;

  const read = (dir: string, name: string) => readFileSync(join(dir, name), "utf8");

  /** The page as the built worker carries it: its OFFLINE_PAGE line, evaluated as JavaScript. */
  function carried(built: string): string {
    const lines = built.split("\n").filter((line) => line.startsWith("const OFFLINE_PAGE ="));
    expect(lines.length).toBe(1);
    const literal = BUILT_LINE.exec(lines[0]);
    expect(literal, "the page's line in the built worker").not.toBeNull();
    const value: unknown = runInNewContext(literal![1]);
    expect(typeof value).toBe("string");
    expect(JSON.parse(literal![1])).toBe(value); // the same text read as JSON
    return value as string;
  }

  it("the source worker carries the placeholder once, as one line of its own", () => {
    expect(count(worker(), PLACEHOLDER)).toBe(1);
    expect(worker().split("\n").filter((line) => line === PAGE_LINE).length).toBe(1);
    // its header says that the page is in the file, and why nothing is stored
    const header = worker().slice(0, worker().indexOf("\nconst "));
    expect(header).toContain("OFFLINE_PAGE");
    expect(header).toContain("src/play-offline.html");
    expect(header).toContain("scripts/offline-page.mjs");
    expect(header).toMatch(/stores nothing/);
    // the id of the build before, and everything that fetched or stored the page, are gone
    expect(worker()).not.toContain("OFFLINE_PAGE_ID");
    expect(worker().slice(header.length)).not.toMatch(/index\.offline\.html|caches\.open|\.add\(|\.put\(|\.match\(/);
    // and the source is pure ASCII, so the built file is too
    expect(worker()).toMatch(/^[\t\n\x20-\x7e]*$/);
  });

  it("copies our page over the engine's and writes the page's text into the worker", () => {
    const play = playDir();
    const done = run(play);
    expect(done.err).toBe("");
    expect(done.status).toBe(0);
    expect(done.out).toContain(`${PAGE_NAME} is ours`);
    expect(done.out).toContain(`${WORKER_NAME} carries it`);

    // the deployed file is ours too: the engine's false sentence never goes out
    expect(readFileSync(join(play, PAGE_NAME)).equals(readFileSync(PAGE_FILE))).toBe(true);
    expect(read(play, PAGE_NAME)).not.toMatch(/first\s+time/i);

    const built = read(play, WORKER_NAME);
    expect(built).not.toContain(PLACEHOLDER);
    expect(built).toMatch(/^[\t\n\x20-\x7e]*$/); // pure ASCII, though the page has a middle dot
    expect(page()).toMatch(/[^\x00-\x7f]/);
    expect(carried(built)).toBe(page());
    expect(Buffer.from(carried(built), "utf8").equals(readFileSync(PAGE_FILE))).toBe(true);

    // one line differs from the source, and nothing else: the worker's rules are the tested ones
    const before = worker().split("\n");
    const after = built.split("\n");
    expect(after.length).toBe(before.length);
    const changed = after.filter((line, i) => line !== before[i]);
    expect(changed.length).toBe(1);
    expect(changed[0]).toMatch(BUILT_LINE);
    expect(before[after.indexOf(changed[0])]).toBe(PAGE_LINE);

    // and it is still a worker a browser can load
    const heard: string[] = [];
    new Function("self", "caches", "fetch", built)({ addEventListener: (type: string) => heard.push(type) }, {}, () => undefined);
    expect(heard).toEqual(["install", "activate", "fetch"]);
  });

  it("carries a page exactly, whatever is in it", () => {
    // Everything that could end a string early, or mean something to the
    // code that fills it in: quotes, a backslash, line breaks, a script's end
    // tag, the dollar patterns of String.replace, letters outside ASCII (one
    // of them outside the first plane) and the two line ends of old JavaScript.
    const awkward =
      "<!doctype html>\r\n<p title=\"a 'quoted' word\">back\\slash \\n \\u0041 `tick` ${not} $& $' $` $$ $1</p>\n" +
      "<script>var s = \"</script>\";</script>\n" +
      "caf\u00e9 \u05e9\u05dc\u05d5\u05dd \u{1F600} \u2028\u2029 \u007f\ttab\n";
    const play = playDir();
    const done = run(play, srcDir({ page: () => awkward }));
    expect(done.err).toBe("");
    expect(done.status).toBe(0);
    const built = read(play, WORKER_NAME);
    expect(built).toMatch(/^[\t\n\x20-\x7e]*$/);
    expect(built).not.toContain(PLACEHOLDER);
    expect(carried(built)).toBe(awkward);
    expect(read(play, PAGE_NAME)).toBe(awkward);
    // the long line is one line: the rest of the worker is as in the source
    expect(built.split("\n").length).toBe(worker().split("\n").length);
  });

  it("a page that differs by one byte gives a worker that differs, the same page the same worker", () => {
    const first = playDir();
    const again = playDir();
    const changed = playDir();
    expect(run(first).status).toBe(0);
    expect(run(again, SRC_DIR).status).toBe(0);
    expect(run(changed, srcDir({ page: (text) => text.replace("connection, then", "connection; then") })).status).toBe(0);

    expect(read(again, WORKER_NAME)).toBe(read(first, WORKER_NAME));
    expect(read(changed, PAGE_NAME)).toContain("Check your connection; then press Reload.");
    expect(read(changed, WORKER_NAME)).not.toBe(read(first, WORKER_NAME));
    expect(carried(read(changed, WORKER_NAME))).toBe(read(changed, PAGE_NAME));
  });

  it("refuses an export that wrote no offline page or no worker, and writes nothing", () => {
    const noPage = playDir([PAGE_NAME]);
    const first = run(noPage);
    expect(first.status).toBe(1);
    expect(first.err).toContain("offline-page: the export wrote no index.offline.html (is the PWA option off?)");
    expect(read(noPage, WORKER_NAME)).toBe(ENGINE_WORKER);

    const emptyPage = playDir();
    writeFileSync(join(emptyPage, PAGE_NAME), "");
    expect(run(emptyPage).status).toBe(1);
    expect(read(emptyPage, WORKER_NAME)).toBe(ENGINE_WORKER);

    const noWorker = playDir([WORKER_NAME]);
    const second = run(noWorker);
    expect(second.status).toBe(1);
    expect(second.err).toContain("offline-page: the export wrote no index.service.worker.js (is the PWA option off?)");
    expect(read(noWorker, PAGE_NAME)).toBe(ENGINE_PAGE);
  });

  it("refuses a worker that does not carry the placeholder exactly once, and writes nothing", () => {
    const cases: [string, (text: string) => string, string][] = [
      ["none", (text) => text.replace(PLACEHOLDER, "a page"), `expected '${PLACEHOLDER}' exactly once in`],
      ["not in single quotes", (text) => text.replace(`'${PLACEHOLDER}'`, `"${PLACEHOLDER}"`), `expected '${PLACEHOLDER}' exactly once in`],
      ["two", (text) => text + `const AGAIN = '${PLACEHOLDER}';\n`, "found 2"],
      // filled in once, and still there: the build would ship a worker that names its own placeholder
      ["a second one in a comment", (text) => text + `// ${PLACEHOLDER}\n`, `still contains ${PLACEHOLDER}`],
    ];
    for (const [name, change, message] of cases) {
      const play = playDir();
      const done = run(play, srcDir({ worker: change }));
      expect(done.status, name).toBe(1);
      expect(done.err, name).toContain("offline-page: ");
      expect(done.err, name).toContain(message);
      expect(read(play, PAGE_NAME), name).toBe(ENGINE_PAGE);
      expect(read(play, WORKER_NAME), name).toBe(ENGINE_WORKER);
    }
  });

  it("refuses a page or a worker it cannot carry whole, and writes nothing", () => {
    const cases: [string, Parameters<typeof srcDir>[0], string][] = [
      ["an empty page", { page: () => "" }, "is empty"],
      // the built worker would still contain the placeholder, inside the page
      ["a page that names the placeholder", { page: (text) => text.replace("Reload.", `Reload. ${PLACEHOLDER}`) }, `still contains ${PLACEHOLDER}`],
      // read as UTF-8 it would come out as another page than the file
      ["a page that is not UTF-8", { page: () => Buffer.from([0x3c, 0x70, 0x3e, 0xe9, 0x3c, 0x2f, 0x70, 0x3e]) }, "is not UTF-8"],
      ["a worker with a letter outside ASCII", { worker: (text) => text + "// caf\u00e9\n" }, "is not pure ASCII"],
    ];
    for (const [name, change, message] of cases) {
      const play = playDir();
      const done = run(play, srcDir(change));
      expect(done.status, name).toBe(1);
      expect(done.err, name).toContain("offline-page: ");
      expect(done.err, name).toContain(message);
      expect(read(play, PAGE_NAME), name).toBe(ENGINE_PAGE);
      expect(read(play, WORKER_NAME), name).toBe(ENGINE_WORKER);
    }
  });

  it("refuses when it is not told the folder, or our own page or worker is missing", () => {
    const usage = run();
    expect(usage.status).toBe(1);
    expect(usage.err).toContain("offline-page: usage: node offline-page.mjs <play folder> [src folder]");

    for (const missing of ["play-offline.html", "play-sw.js"]) {
      const play = playDir();
      const src = srcDir();
      rmSync(join(src, missing));
      const done = run(play, src);
      expect(done.status, missing).toBe(1);
      expect(done.err, missing).toContain("offline-page: cannot read");
      expect(read(play, PAGE_NAME), missing).toBe(ENGINE_PAGE);
      expect(read(play, WORKER_NAME), missing).toBe(ENGINE_WORKER);
    }
  });

  it("build-site.sh refuses an export without the page and runs the helper on dist/play", () => {
    const sh = readFileSync(BUILD, "utf8");
    expect(sh).toContain('if [[ ! -s "$DIST/play/index.offline.html" ]]; then');
    expect(sh).toContain("build-site: the export wrote no play/index.offline.html (is the PWA option off?)");
    const call = 'node "$SITE_DIR/scripts/offline-page.mjs" "$DIST/play"';
    expect(sh.split("\n").filter((line) => line === call).length).toBe(1); // a line of its own, not in a branch
    // the worker goes out only through the helper, which writes the page into it: never as a plain copy
    expect(sh).not.toMatch(/cp "\$SITE_DIR\/src\/play-sw\.js"/);
    expect(sh).not.toMatch(/cp [^\n]*play-offline\.html/);
    // its comments say the design that is built: the page is in the worker, there is no id of it
    const comments = sh
      .slice(sh.indexOf("# ---- the game's service worker"), sh.indexOf("\n" + call + "\n"))
      .replace(/\n# /g, " ");
    expect(comments).toMatch(/writes the page's text into the worker/);
    expect(comments).not.toMatch(/\bid\b|OFFLINE_PAGE_ID|stores the page/);
    // after the export (which writes both files anew), before the build says it is done; it stops the build (set -e)
    expect(sh).toMatch(/^set -euo pipefail$/m);
    const at = sh.indexOf("\n" + call + "\n");
    expect(at).toBeGreaterThan(sh.indexOf("--export-release"));
    expect(sh.indexOf('! -s "$DIST/play/index.offline.html"')).toBeLessThan(at);
    expect(at).toBeLessThan(sh.indexOf("build-site: done"));
    // a page-only rebuild (SKIP_GAME=1) runs it too: it is outside the export's branch
    const branch = sh.slice(sh.indexOf('if [[ "${SKIP_GAME:-0}" == "1"'), at);
    expect(branch).toMatch(/\nfi\n/);
  });
});
