// The six measures (spec 15.28, section 6): the pure counters of one attempt,
// and the grouped rows and their CSV against an in-memory Postgres (pg-mem), or
// a real Postgres when TEST_DATABASE_URL is set (see test/db.js).

import { execFile } from "node:child_process";
import { randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { afterAll, describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { addCounters, countersOf, EDITS, MEASURE_COLUMNS, measureRows, toCsv, viaOf } from "../src/measures.js";
import { EVENT_KINDS, ONS, WHYS } from "../src/schemas.js";
import { createRateLimiter } from "../src/security.js";
import { closeAll, freshPool } from "./db.js";

const run = promisify(execFile);
const SCRIPT = fileURLToPath(new URL("../scripts/measures.mjs", import.meta.url));
const EDGE = "measures-edge";

afterAll(closeAll);

const plan = (t, w = 1) => ({ k: "plan", t, w });
const select = (t, w = 1) => ({ k: "select", t, w, op: "adder" });
const place = (t, cell = [1, 2], w = 1) => ({ k: "place", t, w, op: "adder", cell, dir: 0 });
const move = (t, from, cell, w = 1) => ({ k: "move", t, w, op: "adder", from, cell });
const remove = (t, cell = [1, 2], w = 1) => ({ k: "remove", t, w, cell, how: "key" });
const pulse = (t, w = 1) => ({ k: "pulse", t, w, auto: false });
const hint = (t, w = 1) => ({ k: "hint", t, w, tier: 1 });
const hintClose = (t, by, w = 1) => ({ k: "hint_close", t, w, by });

const counted = (events, over = {}) => countersOf({ outcome: "overload", turns_played: 1, events, ...over });

describe("countersOf", () => {
  it("measure 1: seconds from plan to the first place, per plan", () => {
    const n = counted([plan(0), select(2), place(4.5), place(6, [2, 2]), pulse(8), plan(20, 2), pulse(25, 2)]);
    expect(n.first_place_sum).toBe(4.5);
    expect(n.first_place_n).toBe(1);
  });

  it("measure 1 starts again after a rewind and a restart", () => {
    const n = counted([
      plan(0),
      { k: "rewind", t: 3, w: 1, to: 1 },
      place(4), // no plan since the rewind: belongs to no plan
      plan(10),
      place(12),
      { k: "restart", t: 13, w: 1 },
      place(13.5), // no plan since the restart
      plan(14),
      place(17.5),
    ]);
    expect(n.first_place_sum).toBe(2 + 3.5);
    expect(n.first_place_n).toBe(2);
  });

  it("measures 2 and 4: refuse by why; press and refuse together by on", () => {
    const n = counted([
      plan(0),
      { k: "refuse", t: 1, w: 1, what: "place", why: "occupied", on: "operator", cell: [1, 1] },
      { k: "refuse", t: 2, w: 1, what: "place", why: "blocked", on: "barrier", cell: [2, 1] },
      { k: "refuse", t: 3, w: 1, what: "place", why: "blocked", on: "emitter", cell: [0, 1] },
      { k: "refuse", t: 4, w: 1, what: "rotate", why: "nothing_selected" }, // no `on`: not in measure 4
      { k: "press", t: 5, w: 1, on: "emitter", cell: [0, 1], how: "tap" },
      { k: "press", t: 6, w: 1, on: "empty", cell: [3, 3], how: "hold" },
    ]);
    expect(n.refuse_why).toEqual({ ...Object.fromEntries(WHYS.map((w) => [w, 0])), occupied: 1, blocked: 2, nothing_selected: 1 });
    expect(n.on).toEqual({ ...Object.fromEntries(ONS.map((o) => [o, 0])), operator: 1, barrier: 1, emitter: 2, empty: 1 });
    expect(n.ev.refuse).toBe(4);
    expect(n.ev.press).toBe(2);
  });

  it("measure 3: a hint with no edit before the next pulse, split by who closed it", () => {
    const n = counted([
      plan(0),
      hint(1), hintClose(2, "player"), pulse(3), // idle, closed by the player
      plan(4, 2),
      hint(5, 2), hintClose(6, "auto", 2), pulse(7, 2), // idle, closed by the game
      plan(8, 3),
      hint(9, 3), hintClose(10, "player", 3), place(11, [1, 2], 3), pulse(12, 3), // followed: not idle
      plan(13, 4),
      hint(14, 4), pulse(15, 4), hintClose(15.5, "player", 4), // idle; the close came after the pulse
      plan(16, 5),
      hint(17, 5), // idle: the list ends
    ]);
    expect(n.hints_idle).toBe(4);
    expect(n.hints_idle_closed).toBe(1);
    expect(n.ev.hint).toBe(5);
  });

  it("measure 3 takes every kind of edit as following the hint", () => {
    for (const edit of [place(2), move(2, [1, 2], [2, 2]), { k: "rotate", t: 2, w: 1, cell: [1, 2], dir: 1 }, remove(2)]) {
      expect(EDITS).toContain(edit.k);
      expect(counted([plan(0), hint(1), edit, pulse(3)]).hints_idle).toBe(0);
    }
  });

  it("counts skips, pulses and place-then-remove within one wave", () => {
    const n = counted([
      plan(0),
      place(1, [1, 2]),
      remove(2, [1, 2]), // placed this wave: counted
      remove(2.5, [1, 2]), // nothing placed there any more
      place(3, [4, 4]),
      move(4, [4, 4], [5, 4]),
      remove(5, [5, 4]), // moved to this cell this wave: counted
      place(6, [0, 3]),
      pulse(7),
      { k: "skip", t: 7.5, w: 1, step: 3, steps: 12 },
      plan(9, 2),
      remove(10, [0, 3], 2), // placed in the wave before: not counted
      pulse(11, 2),
      { k: "skip", t: 11.5, w: 2, step: 1, steps: 9 },
    ]);
    expect(n.place_remove).toBe(2);
    expect(n.pulses).toBe(2);
    expect(n.skips).toBe(2);
    expect(n.ev.remove).toBe(4);
  });

  it("counts the attempt itself: wins, first wins and waves played", () => {
    expect(countersOf({ outcome: "win", turns_played: 3, first_win: true, events: [] })).toMatchObject({
      attempts: 1, wins: 1, first_wins: 1, waves_played: 3,
    });
    expect(countersOf({ outcome: "win", turns_played: 2, first_win: false })).toMatchObject({ wins: 1, first_wins: 0 });
    // A loss is never a first win, whatever the key says.
    expect(countersOf({ outcome: "stasis", turns_played: 2, first_win: true })).toMatchObject({ wins: 0, first_wins: 0 });
  });

  it("countersOf an attempt without events gives zeros and attempts 1", () => {
    for (const events of [undefined, null, []]) {
      const n = countersOf({ outcome: "incomplete", turns_played: 0, events });
      expect(n).toEqual({
        attempts: 1, wins: 0, first_wins: 0, waves_played: 0, pulses: 0, skips: 0,
        ev: Object.fromEntries(EVENT_KINDS.map((k) => [k, 0])),
        refuse_why: Object.fromEntries(WHYS.map((w) => [w, 0])),
        on: Object.fromEntries(ONS.map((o) => [o, 0])),
        first_place_sum: 0, first_place_n: 0, hints_idle: 0, hints_idle_closed: 0, place_remove: 0,
      });
    }
  });

  it("does not fail on a stored list that is not what the schema takes", () => {
    const n = counted([null, "plan", { k: "dance", t: 0 }, { k: "refuse", why: "because", on: "moon" }, { k: "place", t: 1 }]);
    expect(n.attempts).toBe(1);
    expect(n.ev.place).toBe(1);
    expect(n.ev.dance).toBeUndefined();
    expect(n.refuse_why.because).toBeUndefined();
    expect(n.on.moon).toBeUndefined();
    expect(countersOf({ outcome: "win", turns_played: 1, events: "plan" }).ev.plan).toBe(0);
  });
});

describe("viaOf", () => {
  it("viaOf: the most used kind, ties touch > mouse > key, unknown when none", () => {
    const e = (via) => ({ k: "pick", t: 0, w: 1, cell: [0, 0], ...(via ? { via } : {}) });
    expect(viaOf([e("key"), e("mouse"), e("mouse"), e()])).toBe("mouse");
    expect(viaOf([e("key"), e("mouse"), e("touch")])).toBe("touch");
    expect(viaOf([e("key"), e("mouse")])).toBe("mouse");
    expect(viaOf([e("key"), e()])).toBe("key");
    expect(viaOf([e(), plan(0)])).toBe("unknown");
    expect(viaOf([])).toBe("unknown");
    expect(viaOf(undefined)).toBe("unknown");
    expect(viaOf([e("pedal"), e("pedal"), e("key")])).toBe("key");
  });
});

describe("addCounters", () => {
  it("sums key by key, nested objects too, and returns the first", () => {
    const into = { attempts: 1, ev: { plan: 1 }, on: {} };
    const out = addCounters(into, { attempts: 2, pulses: 3, ev: { plan: 2, place: 4 }, on: { empty: 1 } });
    expect(out).toBe(into);
    expect(out).toEqual({ attempts: 3, pulses: 3, ev: { plan: 3, place: 4 }, on: { empty: 1 } });
    const a = counted([plan(0), place(2), pulse(3)]);
    const b = counted([plan(0), place(1), pulse(3)], { outcome: "win", first_win: true });
    expect(addCounters(addCounters({}, a), b)).toMatchObject({
      attempts: 2, wins: 1, first_wins: 1, waves_played: 2, pulses: 2, first_place_sum: 3, first_place_n: 2,
      ev: { plan: 2, place: 2, pulse: 2 },
    });
    // The parts are not shared with what was added.
    expect(a.ev.plan).toBe(1);
  });
});

describe("toCsv", () => {
  it("toCsv quotes commas and quotes", () => {
    const text = toCsv(
      [
        { build: "0.26, test", note: 'say "hi"', n: 3, avg: null },
        { build: "plain", note: "two\nlines", n: 0, avg: 1.5 },
      ],
      ["build", "note", "n", "avg"],
    );
    expect(text).toBe('build,note,n,avg\r\n"0.26, test","say ""hi""",3,\r\nplain,"two\nlines",0,1.5\r\n');
  });

  it("gives the header alone for no rows", () => {
    expect(toCsv([], ["a", "b"])).toBe("a,b\r\n");
  });

  it("does not let a sent text start a spreadsheet formula", () => {
    // The build is text from the client; a sheet would run "=..." as a formula.
    expect(toCsv([{ build: "=1+1", n: -2 }, { build: "@x", n: 1 }], ["build", "n"])).toBe("build,n\r\n'=1+1,-2\r\n'@x,1\r\n");
  });
});

// --- the grouped rows --------------------------------------------------------

const context = (over = {}) => ({
  lang: "nl", form: "portrait", compact: true, font_scale: 1, touch_only: true,
  reduced_motion: false, timer: "standard", tutorial: "none", ...over,
});

const viaEvents = (via, pulses = 1) => [
  plan(0),
  { ...place(2), via },
  ...Array.from({ length: pulses }, (_, i) => ({ ...pulse(3 + i), via })),
];

let stamp = 0;

function attempt(over = {}) {
  stamp += 1;
  return {
    client_id: randomUUID(), level: 3, attempt_no: 1, outcome: "overload", stars: 0, score: 0,
    turns_played: 1, turns_total: 3, chaos: null, hints_used: 0, rewinds_used: 0, lost_total: 0,
    time_total: 30, time_plan: 20, time_replay: 10,
    finished_at: new Date(Date.UTC(2026, 10, 19, 10, 0, stamp)).toISOString(),
    first_win: false, events: viaEvents("touch"), context: context(),
    ...over,
  };
}

async function database() {
  const pool = await freshPool();
  const limits = { rateLimiter: createRateLimiter({ limit: 1e6 }), signupLimiter: createRateLimiter({ limit: 1e6 }), adminLimiter: createRateLimiter({ limit: 1e6 }) };
  const app = createApp({ pool, edgeSecret: EDGE, adminToken: "measures-admin-token", ...limits, log: () => {} });
  const send = async (tester, attempts, over = {}) => {
    const res = await app.request("/events/attempt", {
      method: "POST",
      headers: { "content-type": "application/json", "x-edge-secret": EDGE, "x-client-ip": "203.0.113.9" },
      body: JSON.stringify({ tester_id: tester, build: "0.26.0", platform: "web", detail: "detailed", attempts, ...over }),
    });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ accepted: attempts.length });
  };
  return { pool, send };
}

const testers = (n) => Array.from({ length: n }, () => randomUUID());

describe("measureRows", () => {
  it("gives one row per build, language, input kind and form", async () => {
    const { pool, send } = await database();
    for (const t of testers(5)) {
      await send(t, [
        attempt({
          turns_played: 2,
          events: [
            plan(0),
            { ...place(2), via: "touch" },
            { k: "refuse", t: 3, w: 1, via: "touch", what: "place", why: "occupied", on: "operator", cell: [1, 2] },
            { k: "press", t: 3.5, w: 1, via: "touch", on: "emitter", cell: [0, 0], how: "tap" },
            hint(4), hintClose(4.5, "player"),
            { ...pulse(5), via: "touch" },
            { k: "skip", t: 5.5, w: 1, via: "touch", step: 1, steps: 4 },
            plan(8, 2),
            { ...place(11, [2, 2], 2), via: "touch" },
            { ...remove(12, [2, 2], 2), via: "touch" },
            { ...pulse(13, 2), via: "touch" },
          ],
        }),
      ]);
    }
    for (const t of testers(5)) await send(t, [attempt({ events: viaEvents("key"), context: context({ lang: "en", form: "landscape" }) })]);
    for (const t of testers(5)) await send(t, [attempt()], { build: "0.27.0" });

    const rows = await measureRows(pool);
    expect(rows.map((r) => [r.build, r.lang, r.via, r.form])).toEqual([
      ["0.26.0", "en", "key", "landscape"],
      ["0.26.0", "nl", "touch", "portrait"],
      ["0.27.0", "nl", "touch", "portrait"],
    ]);
    expect(Object.keys(rows[0])).toEqual(MEASURE_COLUMNS);
    expect(rows[1]).toMatchObject({
      testers: 5, attempts: 5,
      first_place_avg: 2.5, // (2 + 3) / 2 for each attempt
      refuses_per_wave: 0.5, // 1 refusal over 2 planned waves
      refuse_occupied: 5, refuse_blocked: 0,
      hints_idle: 5, hints_idle_closed: 5, // no edit between the hint and its pulse
      on_operator: 5, on_emitter: 5, on_empty: 0,
      skips_per_attempt: 1,
      pulses_to_first_win_avg: null,
      place_remove: 5,
    });
    expect(rows[0]).toMatchObject({ testers: 5, attempts: 5, first_place_avg: 2, refuses_per_wave: 0, skips_per_attempt: 0 });
  });

  it("measure 2: refusals over the waves of the whole log, also those before a restart, undone by a rewind or never pulsed", async () => {
    const { pool, send } = await database();
    const refuse = (t, w = 1) => ({ k: "refuse", t, w, via: "touch", what: "place", why: "occupied", on: "operator", cell: [1, 2] });
    for (const t of testers(5)) {
      await send(t, [
        // Three tries of wave 1, one refusal in each; the summary knows the last run only.
        attempt({
          turns_played: 1,
          events: [
            plan(0), refuse(1), pulse(2),
            plan(3, 2), { k: "rewind", t: 4, w: 2, via: "touch", to: 1 },
            plan(4), refuse(5), pulse(6),
            { k: "restart", t: 7, w: 2, via: "touch" },
            plan(7), refuse(8), pulse(9),
          ],
        }),
        // Left while planning wave 1: no wave played, two refusals.
        attempt({ attempt_no: 2, outcome: "incomplete", stars: 0, turns_played: 0, events: [plan(0), refuse(1), refuse(2)] }),
      ]);
    }
    const rows = await measureRows(pool);
    expect(rows.length).toBe(1);
    // 5 refusals over the 5 waves the log planned (4 + 1), not over turns_played (1 + 0).
    expect(rows[0]).toMatchObject({ attempts: 10, refuse_occupied: 25, refuses_per_wave: 1 });
  });

  it("measure 6: pulses up to and including the first win, over earlier attempts of that tester and level", async () => {
    const { pool, send } = await database();
    const [first, ...others] = testers(5);
    // In one batch and out of order: the order is the attempt's own, not the arrival.
    await send(first, [
      attempt({ attempt_no: 3, outcome: "win", stars: 2, first_win: true, events: viaEvents("touch", 3) }),
      attempt({ attempt_no: 1, events: viaEvents("touch", 4) }),
      attempt({ attempt_no: 2, events: viaEvents("touch", 2) }),
      attempt({ attempt_no: 4, outcome: "win", stars: 3, events: viaEvents("touch", 5) }), // after the first win
      attempt({ level: 4, attempt_no: 1, events: viaEvents("touch", 7) }), // another level
    ]);
    // An attempt without an actions row (an older build) has no pulses to give.
    await send(first, [attempt({ attempt_no: 1, events: undefined, context: undefined, first_win: undefined })]);
    await send(others[0], [attempt({ attempt_no: 1, outcome: "win", stars: 1, first_win: true, events: viaEvents("touch", 1) })]);
    for (const t of others.slice(1)) await send(t, [attempt()]); // never won

    const rows = await measureRows(pool);
    expect(rows.length).toBe(1);
    expect(rows[0].testers).toBe(5);
    expect(rows[0].attempts).toBe(9);
    expect(rows[0].pulses_to_first_win_avg).toBe((4 + 2 + 3 + 1) / 2);
  });

  it("measure 6 is per build: an older build's first win at the same level number never hides a newer one", async () => {
    const { pool, send } = await database();
    const [first, ...others] = testers(5);
    // On 0.41.1 old level 2 is won at once (attempt 1); on 0.42.0 the new
    // level 2 is missed once and then won (attempts 1 and 2).
    await send(first, [attempt({ level: 2, attempt_no: 1, outcome: "win", stars: 2, first_win: true, events: viaEvents("touch", 4) })], { build: "0.41.1" });
    await send(first, [
      attempt({ level: 2, attempt_no: 1, events: viaEvents("touch", 1) }),
      attempt({ level: 2, attempt_no: 2, outcome: "win", stars: 3, first_win: true, events: viaEvents("touch", 1) }),
    ], { build: "0.42.0" });
    for (const t of others) {
      await send(t, [attempt({ level: 2 })], { build: "0.41.1" });
      await send(t, [attempt({ level: 2 })], { build: "0.42.0" });
    }

    const rows = await measureRows(pool);
    const fresh = rows.find((r) => r.build === "0.42.0");
    const old = rows.find((r) => r.build === "0.41.1");
    expect(old.pulses_to_first_win_avg).toBe(4);
    expect(fresh.pulses_to_first_win_avg).toBe(1 + 1);
  });

  it("leaves out groups under 5 testers", async () => {
    const { pool, send } = await database();
    for (const t of testers(5)) await send(t, [attempt()]);
    const alone = randomUUID();
    await send(alone, [attempt({ context: context({ lang: "rm" }) }), attempt({ context: context({ lang: "rm" }), attempt_no: 2 })]);

    const rows = await measureRows(pool);
    expect(rows.length).toBe(1);
    expect(rows[0]).toMatchObject({ lang: "nl", via: "touch", form: "portrait", testers: 5, attempts: 5 });
    // The lone tester is in no row, not merged into another.
    expect(JSON.stringify(rows)).not.toContain(alone);
    // The floor is the caller's to lower, for a look at one's own test data.
    expect((await measureRows(pool, { minTesters: 1 })).map((r) => [r.lang, r.testers, r.attempts])).toEqual([
      ["nl", 5, 5],
      ["rm", 1, 2],
    ]);
  });

  it("names a missing language, input kind or form unknown, and takes an attempt without events", async () => {
    const { pool, send } = await database();
    for (const t of testers(5)) await send(t, [attempt({ events: undefined, context: undefined, waves: [{ wave: 1, plan: 5, replay: 3, auto: false }] })]);
    const rows = await measureRows(pool);
    expect(rows.length).toBe(1);
    expect(rows[0]).toMatchObject({
      lang: "unknown", via: "unknown", form: "unknown", testers: 5, attempts: 5,
      // No log, so no wave to divide by: empty, not 0 refusals per wave.
      first_place_avg: null, refuses_per_wave: null, skips_per_attempt: 0, pulses_to_first_win_avg: null,
    });
  });

  it("gives no rows for an empty database, and a row holds no tester id", async () => {
    const { pool, send } = await database();
    expect(await measureRows(pool)).toEqual([]);
    const ids = testers(5);
    for (const t of ids) await send(t, [attempt()]);
    const csv = toCsv(await measureRows(pool), MEASURE_COLUMNS);
    expect(csv.split("\r\n")[0]).toBe(MEASURE_COLUMNS.join(","));
    expect(csv.split("\r\n").length).toBe(3);
    for (const id of ids) expect(csv).not.toContain(id);
  });
});

describe("scripts/measures.mjs", () => {
  it("exits 2 and says how to run it without DATABASE_URL", async () => {
    const env = { ...process.env };
    delete env.DATABASE_URL;
    const err = await run(process.execPath, [SCRIPT], { env }).catch((e) => e);
    expect(err.code).toBe(2);
    expect(err.stderr).toContain("DATABASE_URL");
    expect(err.stdout).toBe("");
  });
});
