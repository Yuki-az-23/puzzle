// Shared by test/play-offline.test.ts and test/play-sw.test.ts: runs the real
// build step (scripts/offline-page.mjs) on folders of its own, so the tests
// read the worker a browser would get (the page written into it), never
// src/play-sw.js with its placeholder.
import { spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const path = (rel: string) => fileURLToPath(new URL(rel, import.meta.url));
export const SRC_DIR = path("../src");
export const PAGE_FILE = path("../src/play-offline.html");
export const WORKER_FILE = path("../src/play-sw.js");
export const HELPER = path("../scripts/offline-page.mjs");

export const PAGE_NAME = "index.offline.html";
export const WORKER_NAME = "index.service.worker.js";

/** What the Godot export writes: the page with the false sentence, and its cache-first worker. */
export const ENGINE_PAGE = "<h1>You are offline</h1><p>This application requires an Internet connection to run for the first time.</p>";
export const ENGINE_WORKER = "// Godot's cache-first worker\n";

/** Temp folders that remove themselves: call `clean()` after each test. */
export function folders() {
  const made: string[] = [];

  /** A folder like dist/play/ right after the export; `without` names files the export did not write. */
  function playDir(without: string[] = []): string {
    const dir = mkdtempSync(join(tmpdir(), "offline-page-play-"));
    made.push(dir);
    const files: Record<string, string> = {
      "index.html": "<title>game</title>",
      [PAGE_NAME]: ENGINE_PAGE,
      [WORKER_NAME]: ENGINE_WORKER,
    };
    for (const [name, text] of Object.entries(files)) if (!without.includes(name)) writeFileSync(join(dir, name), text);
    return dir;
  }

  /** A copy of src/ whose page or worker a test may change (a Buffer is written as it is). */
  function srcDir(change: { page?: (text: string) => string | Buffer; worker?: (text: string) => string | Buffer } = {}): string {
    const dir = mkdtempSync(join(tmpdir(), "offline-page-src-"));
    made.push(dir);
    cpSync(PAGE_FILE, join(dir, "play-offline.html"));
    cpSync(WORKER_FILE, join(dir, "play-sw.js"));
    if (change.page) writeFileSync(join(dir, "play-offline.html"), change.page(readFileSync(PAGE_FILE, "utf8")));
    if (change.worker) writeFileSync(join(dir, "play-sw.js"), change.worker(readFileSync(WORKER_FILE, "utf8")));
    return dir;
  }

  function clean() {
    for (const dir of made.splice(0)) rmSync(dir, { recursive: true, force: true });
  }

  return { playDir, srcDir, clean };
}

/** Runs the build step as build-site.sh does: `node offline-page.mjs <play folder> [src folder]`. */
export function runHelper(...args: string[]) {
  const done = spawnSync(process.execPath, [HELPER, ...args], { encoding: "utf8" });
  return { status: done.status, out: done.stdout, err: done.stderr };
}

/** The worker the build writes from src/ as it is, and the bytes of the page it was built from. */
export function builtWorker(): { worker: string; page: Buffer } {
  const temp = folders();
  try {
    const play = temp.playDir();
    const done = runHelper(play);
    if (done.status !== 0) throw new Error(`offline-page.mjs failed (${done.status}): ${done.err}`);
    return { worker: readFileSync(join(play, WORKER_NAME), "utf8"), page: readFileSync(PAGE_FILE) };
  } finally {
    temp.clean();
  }
}
