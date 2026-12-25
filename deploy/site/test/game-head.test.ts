// The scripts the game's page runs before the engine (export_presets.cfg, the
// "Web" preset's html/head_include). One tells the engine at most 2 pixels a
// point, so a phone with 3 draws 2.25 times fewer. One drops the browser's copy
// of a finger's movement: the engine hears "touchmove" and "pointermove" both,
// so a page ran twice as far as the finger, and a tap that shook by 5 px was a
// swipe. One takes a touch that the phone cancels (a call, the swipe that leaves
// the browser) far off the screen before it lifts it: the engine reads
// "touchcancel" as a lift, so a finger that came up over Pulse from the screen's
// lower edge sent the wave. They run here on a stand-in for the browser's
// window. The preset's text is checked by tests/unit/test_web_preset.gd.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";
import { expect, test } from "vitest";

const PRESETS = fileURLToPath(new URL("../../../export_presets.cfg", import.meta.url));

/** The page's scripts of the preset called "Web". */
function scripts(): string[] {
  const text = readFileSync(PRESETS, "utf8");
  const preset = text.slice(text.indexOf('name="Web"'));
  const line = /^html\/head_include="(.*)"$/m.exec(preset);
  if (!line) throw new Error("no head include");
  const head = line[1].replace(/\\"/g, '"');
  return [...head.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
}

/** The pixel ratio the engine reads in a browser whose own one is `own()`. */
function told(own: () => number): number {
  const window = {} as { devicePixelRatio: number };
  Object.defineProperty(window, "devicePixelRatio", { configurable: true, enumerable: true, get: own });
  for (const code of scripts()) runInNewContext(code, { window, navigator: {}, Object, Math });
  return window.devicePixelRatio;
}

test("a phone with 3 pixels a point is told 2", () => {
  expect(told(() => 3)).toBe(2);
  expect(told(() => 3.5)).toBe(2);
});

test("a screen with fewer keeps its own", () => {
  expect(told(() => 2)).toBe(2);
  expect(told(() => 1.5)).toBe(1.5);
  expect(told(() => 1)).toBe(1);
});

test("it follows the screen when the ratio changes (page zoom, another monitor)", () => {
  let own = 1;
  const window = {} as { devicePixelRatio: number };
  Object.defineProperty(window, "devicePixelRatio", { configurable: true, enumerable: true, get: () => own });
  for (const code of scripts()) runInNewContext(code, { window, navigator: {}, Object, Math });
  expect(window.devicePixelRatio).toBe(1);
  own = 3;
  expect(window.devicePixelRatio).toBe(2);
});

test("a browser that gives the ratio another way is left alone", () => {
  const window = { devicePixelRatio: 3 };
  for (const code of scripts()) runInNewContext(code, { window, navigator: {}, Object, Math });
  expect(window.devicePixelRatio).toBe(3);
});

/** A window whose events the page's scripts and then the engine hear; `heard` counts the engine's pointer movements. */
function page() {
  type Listener = (event: object) => void;
  const listeners: { type: string; run: Listener; capture: boolean }[] = [];
  const window = {
    addEventListener(type: string, run: Listener, options?: boolean | { capture?: boolean }) {
      listeners.push({ type, run, capture: typeof options === "object" ? options.capture === true : options === true });
    },
  };
  // What the page's scripts make themselves goes through the same window.
  class Event {
    constructor(public type: string) {}
  }
  for (const code of scripts()) runInNewContext(code, { window, navigator: {}, Object, Math, Event });
  const engine = { heard: 0, touches: [] as string[] };
  window.addEventListener("pointermove", () => (engine.heard += 1), false);
  for (const type of ["touchstart", "touchmove", "touchend", "touchcancel"]) {
    window.addEventListener(type, (event) => {
      const changed = (event as { changedTouches?: { identifier: number; clientX: number; clientY: number }[] }).changedTouches ?? [];
      for (const t of changed) engine.touches.push(`${type} ${t.identifier} ${t.clientX},${t.clientY}`);
    });
  }
  const send = (type: string, event: object = {}) => {
    let stopped = false;
    const whole = Object.assign(event, { type, target, stopImmediatePropagation: () => (stopped = true) });
    for (const capture of [true, false]) {
      for (const one of listeners) if (!stopped && one.type === type && one.capture === capture) one.run(whole);
    }
  };
  const target = { dispatchEvent: (event: { type: string }) => send(event.type, event) };
  return { engine, send };
}

test("a finger's movement reaches the engine once, as a touch", () => {
  const { engine, send } = page();
  send("touchstart", { touches: [{}] });
  send("pointermove", { pointerType: "touch" });
  send("pointermove", { pointerType: "pen" });
  expect(engine.heard).toBe(0);
  // One of two fingers is lifted: the other still moves.
  send("touchstart", { touches: [{}, {}] });
  send("touchend", { touches: [{}] });
  send("pointermove", { pointerType: "touch" });
  expect(engine.heard).toBe(0);
});

test("a mouse and a hovering pen are heard as before", () => {
  const { engine, send } = page();
  send("pointermove", { pointerType: "mouse" });
  send("pointermove", { pointerType: "pen" });
  expect(engine.heard).toBe(2);
  send("touchstart", { touches: [{}] });
  send("pointermove", { pointerType: "mouse" });
  expect(engine.heard).toBe(3);
  for (const end of ["touchend", "touchcancel"]) {
    send("touchstart", { touches: [{}] });
    send(end, { touches: [], changedTouches: [] });
    send("pointermove", { pointerType: "pen" });
  }
  expect(engine.heard).toBe(5);
});

test("a touch the phone takes away is lifted far off the screen", () => {
  const { engine, send } = page();
  const at = { identifier: 3, clientX: 200, clientY: 640 };
  send("touchstart", { touches: [at], changedTouches: [at] });
  send("touchcancel", { touches: [], changedTouches: [at] });
  // It leaves whatever it lies on first (a button reads that, not the lift's place).
  expect(engine.touches).toEqual(["touchstart 3 200,640", "touchmove 3 -100000,-100000", "touchend 3 -100000,-100000"]);
  // The finger is up: a hovering pen is heard again.
  send("pointermove", { pointerType: "pen" });
  expect(engine.heard).toBe(1);
});

test("a finger that lifts by itself is left alone", () => {
  const { engine, send } = page();
  const at = { identifier: 0, clientX: 20, clientY: 30 };
  send("touchstart", { touches: [at], changedTouches: [at] });
  send("touchmove", { touches: [at], changedTouches: [at] });
  send("touchend", { touches: [], changedTouches: [at] });
  expect(engine.touches).toEqual(["touchstart 0 20,30", "touchmove 0 20,30", "touchend 0 20,30"]);
});
