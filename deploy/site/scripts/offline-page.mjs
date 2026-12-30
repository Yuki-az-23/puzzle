// Puts the game's offline page and service worker into the export:
//
//   node scripts/offline-page.mjs dist/play [src folder]
//
// - writes src/play-sw.js to <play>/index.service.worker.js with the whole
//   text of src/play-offline.html in place of the worker's placeholder,
//   '__OFFLINE_PAGE__' (quotes included): a JavaScript string in which every
//   character outside printable ASCII is written as \uXXXX, so the worker's
//   file is pure ASCII and reads the same whatever a browser takes it for.
//   The worker answers with that string when the game's start page cannot be
//   fetched. It fetches and stores no page: a worker that did could miss the
//   one request and keep an old page for good (src/play-sw.js says more).
//   A changed page is a changed worker, so a returning player's browser
//   installs it again;
// - copies src/play-offline.html over <play>/index.offline.html. Nothing of
//   ours asks for that file any more, but the export writes it and it is
//   deployed: the engine's own page says the game needs a connection "to run
//   for the first time", and this game needs one each time it starts. That
//   sentence must not be served from our site under any address.
//
// Fails (exit 1), and writes nothing, when the export wrote no
// index.offline.html or no index.service.worker.js (the engine asks for both
// by these names, so the PWA option must be on); when our page or worker
// cannot be read, or the page is empty or not UTF-8; unless the worker
// carries the quoted placeholder exactly once; and when the worker it built
// still contains the placeholder (a second one in a comment, or the page
// itself names it), is not pure ASCII, or does not give the page back.
// The second argument (default: ../src beside this script) is for
// test/play-offline.test.ts.
import { readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const PLACEHOLDER = "__OFFLINE_PAGE__";
const QUOTED = `'${PLACEHOLDER}'`;

function fail(message) {
  console.error(`offline-page: ${message}`);
  process.exit(1);
}

function read(file) {
  try {
    return readFileSync(file);
  } catch (err) {
    return fail(`cannot read ${file} (${err.code ?? err.message})`);
  }
}

/** `text` as a JavaScript string literal of printable ASCII alone. */
function asciiLiteral(text) {
  // JSON.stringify escapes the quote, the backslash and the control characters;
  // the rest (DEL, every letter outside ASCII, the line ends U+2028 and
  // U+2029) goes out code unit by code unit, an astral letter as its pair.
  return JSON.stringify(text).replace(/[^\x20-\x7e]/g, (unit) => "\\u" + unit.charCodeAt(0).toString(16).padStart(4, "0"));
}

const playDir = process.argv[2];
if (!playDir || process.argv.length > 4) {
  fail("usage: node offline-page.mjs <play folder> [src folder]");
}
const srcDir = process.argv[3] ?? join(dirname(fileURLToPath(import.meta.url)), "..", "src");
const pageFile = join(srcDir, "play-offline.html");
const workerFile = join(srcDir, "play-sw.js");
const PAGE_NAME = "index.offline.html";
const WORKER_NAME = "index.service.worker.js";

// Everything is checked before anything is written.
for (const name of [PAGE_NAME, WORKER_NAME]) {
  const size = statSync(join(playDir, name), { throwIfNoEntry: false })?.size ?? 0;
  if (size === 0) {
    fail(`the export wrote no ${name} (is the PWA option off?) in ${playDir}`);
  }
}
const page = read(pageFile);
if (page.length === 0) {
  fail(`${pageFile} is empty`);
}
// The worker answers with the text encoded as UTF-8 again: it must give the file's bytes.
const text = page.toString("utf8");
if (!Buffer.from(text, "utf8").equals(page)) {
  fail(`${pageFile} is not UTF-8`);
}
const worker = read(workerFile).toString("utf8");
const found = worker.split(QUOTED).length - 1;
if (found !== 1) {
  fail(`expected ${QUOTED} exactly once in ${workerFile}, found ${found}`);
}

const literal = asciiLiteral(text);
// A function, not a string: in a replacement string "$&" and its kin stand for parts of the match.
const built = worker.replace(QUOTED, () => literal);
if (built.includes(PLACEHOLDER)) {
  fail(`the built worker still contains ${PLACEHOLDER} (a second one in ${workerFile}, or in ${pageFile})`);
}
if (/[^\t\n\x20-\x7e]/.test(built)) {
  fail(`the built worker is not pure ASCII (a letter outside ASCII, or a line end that is not \\n, in ${workerFile})`);
}
if (JSON.parse(literal) !== text || built.split(literal).length !== 2) {
  fail(`could not write the page into ${workerFile}`);
}

writeFileSync(join(playDir, PAGE_NAME), page);
writeFileSync(join(playDir, WORKER_NAME), built);
console.log(`offline-page: ${PAGE_NAME} is ours, and ${WORKER_NAME} carries it (${page.length} bytes)`);
