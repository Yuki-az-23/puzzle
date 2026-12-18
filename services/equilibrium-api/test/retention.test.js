// Retention (spec 15.28, sections 4.3 and 4.6): a month is summed into the
// public totals, then play data older than three months is deleted. Against an
// in-memory Postgres (pg-mem), or a real one when TEST_DATABASE_URL is set (see
// test/db.js). Rows are inserted directly, with a chosen created_at; the time
// of a run is always given, never the clock.

import { randomUUID } from "node:crypto";
import { afterAll, beforeEach, describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { countersOf } from "../src/measures.js";
import {
  cutoff,
  deleteExpired,
  MIN_GROUP,
  publicBuild,
  RETENTION_MONTHS,
  retentionStart,
  runRetention,
  TOTALS_COLUMNS,
  totalsRows,
} from "../src/retention.js";
import { EVENT_KINDS, ONS, WHYS } from "../src/schemas.js";
import { createRateLimiter } from "../src/security.js";
import { closeAll, freshPool } from "./db.js";

const NOW = new Date("2027-06-10T00:00:00Z"); // cutoff 2027-03-10
const START = new Date("2027-01-01T00:00:00Z");
const EDGE = "retention-edge";

let pool;

beforeEach(async () => {
  pool = await freshPool();
});

afterAll(closeAll);

const count = async (sql, params = []) => Number((await pool.query(sql, params)).rows[0].n);
const day = (text) => new Date(`${text}T12:00:00Z`);

const plan = (t) => ({ k: "plan", t, w: 1 });
const context = (over = {}) => ({
  lang: "nl", form: "portrait", compact: true, font_scale: 1, touch_only: true,
  reduced_motion: false, timer: "standard", tutorial: "none", ...over,
});
/** A log with one plan, one place and `pulses` pulses, every action by `via`. */
const events = (via = "touch", pulses = 1) => [
  plan(0),
  { k: "place", t: 2, w: 1, op: "adder", cell: [1, 2], dir: 0, via },
  ...Array.from({ length: pulses }, (_, i) => ({ k: "pulse", t: 3 + i, w: 1, auto: false, via })),
];

async function addTester(id = randomUUID(), lastSeen = day("2027-06-01")) {
  await pool.query("INSERT INTO testers (id, first_seen, last_seen) VALUES ($1, $2, $2)", [id, lastSeen]);
  return id;
}

/**
 * One stored attempt. `actions` is {events, context}, or null for an attempt
 * that sent none (Results only, or Detailed under the earlier text).
 */
async function addAttempt(tester, createdAt, over = {}) {
  const a = {
    level: 3, build: "0.26.0", outcome: "overload", first_win: false, attempt_no: 1, turns: 0,
    actions: { events: events(), context: context() },
    ...over,
  };
  const id = randomUUID();
  await pool.query(
    `INSERT INTO attempts (id, client_id, tester_id, level, attempt_no, outcome, stars, score,
       turns_played, turns_total, chaos, hints_used, rewinds_used, lost_total,
       time_total, time_plan, time_replay, finished_at, build, platform, detail, first_win, created_at)
     VALUES ($1, $2, $3, $4, $5, $6, 0, 0, 1, 3, NULL, 0, 0, 0, 30, 20, 10, $7, $8, 'web', $9, $10, $7)`,
    [id, randomUUID(), tester, a.level, a.attempt_no, a.outcome, createdAt, a.build, a.actions ? "detailed" : "anonymous", a.first_win],
  );
  for (let wave = 1; wave <= a.turns; wave++) {
    await pool.query(
      "INSERT INTO attempt_turns (attempt_id, wave, layout, losses, collected, lost, chaos_after) VALUES ($1, $2, '[]', '[]', 0, 0, NULL)",
      [id, wave],
    );
  }
  if (a.actions) {
    await pool.query("INSERT INTO attempt_actions (attempt_id, events, context) VALUES ($1, $2, $3)", [
      id,
      JSON.stringify(a.actions.events),
      a.actions.context === undefined ? null : JSON.stringify(a.actions.context),
    ]);
  }
  return id;
}

/** `n` new testers, each with one attempt made by `over`. Returns the tester ids. */
async function group(n, createdAt, over = {}) {
  const ids = [];
  for (let i = 0; i < n; i++) {
    const tester = await addTester();
    await addAttempt(tester, createdAt, over);
    ids.push(tester);
  }
  return ids;
}

const key = (r) => [r.month, r.level, r.build, r.lang, r.via, r.form].join(" ");

describe("the rules", () => {
  it("keeps three months and groups of five", () => {
    expect(RETENTION_MONTHS).toBe(3);
    expect(MIN_GROUP).toBe(5);
  });

  it("cutoff is three calendar months back, in UTC", () => {
    expect(cutoff(NOW).toISOString()).toBe("2027-03-10T00:00:00.000Z");
    expect(cutoff(new Date("2027-01-15T08:30:00Z")).toISOString()).toBe("2026-10-15T08:30:00.000Z");
    // A day the earlier month does not have is that month's last day.
    expect(cutoff(new Date("2027-05-31T12:00:00Z")).toISOString()).toBe("2027-02-28T12:00:00.000Z");
    expect(cutoff(new Date("2028-05-30T00:00:00Z")).toISOString()).toBe("2028-02-29T00:00:00.000Z");
  });

  it("retentionStart reads RETENTION_START and is null for a missing or unreadable value", () => {
    expect(retentionStart({ RETENTION_START: "2027-01-15" }).toISOString()).toBe("2027-01-15T00:00:00.000Z");
    expect(retentionStart({ RETENTION_START: " 2027-01-15 " }).toISOString()).toBe("2027-01-15T00:00:00.000Z");
    for (const value of [undefined, "", "soon", "2027-02-31", "2027-1-5", "15.01.2027", "2027-01-15T10:00:00Z", "true"]) {
      expect(retentionStart({ RETENTION_START: value }), String(value)).toBe(null);
    }
    expect(retentionStart({})).toBe(null);
  });

  it("the columns: the key, every counter of an attempt, and pulses_to_first_win", () => {
    const names = TOTALS_COLUMNS.map(([name]) => name);
    expect(names.slice(0, 6)).toEqual(["month", "level", "build", "lang", "via", "form"]);
    expect(new Set(names).size).toBe(names.length);
    for (const k of EVENT_KINDS) expect(names).toContain(`ev_${k}`);
    for (const why of WHYS) expect(names).toContain(`refuse_${why}`);
    for (const on of ONS) expect(names).toContain(`on_${on}`);
    const plain = Object.entries(countersOf({ outcome: "win", events: [] }))
      .filter(([, value]) => typeof value === "number")
      .map(([name]) => name);
    expect(plain).toContain("first_wins");
    for (const name of plain) expect(names).toContain(name);
    expect(names.at(-1)).toBe("pulses_to_first_win");
    for (const [name, description] of TOTALS_COLUMNS) expect(description.length, name).toBeGreaterThan(10);
    expect(Object.fromEntries(TOTALS_COLUMNS).pulses_to_first_win).toMatch(/same month.*earlier months are not included/);
    // Nothing that could say who or exactly when.
    expect(names.join(" ")).not.toMatch(/tester|attempt_id|client|day|date|time|_at\b/);
  });
});

describe("runRetention", () => {
  it("does nothing while no start date is given", async () => {
    const old = await group(5, day("2026-12-10"), { turns: 1 });
    await addTester(randomUUID(), day("2026-01-01"));
    expect(await runRetention(pool, NOW, null)).toEqual({ months_summed: [], unsummed: 0, attempts_deleted: 0, testers_deleted: 0 });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(5);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(5);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(5);
    expect(await count("SELECT count(*) AS n FROM testers")).toBe(old.length + 1);
    expect(await count("SELECT count(*) AS n FROM totals_months")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM public_totals")).toBe(0);
  });

  it("sums only attempts that have an actions row and were created on or after the start date", async () => {
    const start = new Date("2027-02-05T00:00:00Z");
    await group(5, day("2027-02-10"), { turns: 2 });
    await group(3, day("2027-02-11"), { actions: null }); // Results only
    await group(1, day("2027-02-03")); // an actions row, from before the start
    await group(2, day("2027-01-20"), { actions: null }); // a month with nothing to sum

    const out = await runRetention(pool, NOW, start);
    expect(out).toEqual({ months_summed: ["2027-01", "2027-02"], unsummed: 0, attempts_deleted: 11, testers_deleted: 0 });

    const rows = await totalsRows(pool);
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({
      month: "2027-02", level: 3, build: "0.26.0", lang: "nl", via: "touch", form: "portrait",
      attempts: 5, wins: 0, pulses: 5, ev_plan: 5, ev_place: 5, ev_pulse: 5, first_place_sum: 10, first_place_n: 5,
    });
    for (const table of ["attempts", "attempt_turns", "attempt_actions"]) {
      expect(await count(`SELECT count(*) AS n FROM ${table}`), table).toBe(0);
    }
    const months = (await pool.query("SELECT month FROM totals_months ORDER BY month")).rows.map((r) => r.month);
    expect(months).toEqual(["2027-01", "2027-02"]);
  });

  it("sums a month only once its first day is three months old", async () => {
    await group(5, day("2027-02-10"));
    await group(5, day("2027-03-02"));
    // 2027-05-31: the cutoff is 2027-02-28, so March's first day is not there yet.
    const out = await runRetention(pool, new Date("2027-05-31T00:00:00Z"), START);
    expect(out.months_summed).toEqual(["2027-02"]);
    expect((await totalsRows(pool)).map((r) => r.month)).toEqual(["2027-02"]);
    expect(out.attempts_deleted).toBe(5);
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(5);
    // The next day it is.
    const next = await runRetention(pool, new Date("2027-06-01T00:00:00Z"), START);
    expect(next.months_summed).toEqual(["2027-03"]);
    expect(next.attempts_deleted).toBe(0);
  });

  it("an attempt from the last day of a summed month is in the totals and stays stored until its own 3 months", async () => {
    await group(5, day("2027-03-31"), { turns: 1 });
    const out = await runRetention(pool, NOW, START);
    expect(out).toMatchObject({ months_summed: ["2027-03"], attempts_deleted: 0 });
    expect((await totalsRows(pool))[0]).toMatchObject({ month: "2027-03", attempts: 5 });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(5);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(5);

    expect((await runRetention(pool, new Date("2027-06-30T00:00:00Z"), START)).attempts_deleted).toBe(0);
    const later = await runRetention(pool, new Date("2027-07-01T00:00:00Z"), START);
    expect(later).toMatchObject({ months_summed: [], attempts_deleted: 5 });
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(0);
    expect((await totalsRows(pool))[0]).toMatchObject({ month: "2027-03", attempts: 5 });
  });

  it("first_wins and pulses_to_first_win: that tester's pulses on that level within the month, up to and including the first win", async () => {
    const tester = await addTester();
    const withPulses = (n, over = {}) => ({ actions: { events: events("touch", n), context: context() }, ...over });
    await addAttempt(tester, day("2027-01-25"), withPulses(9)); // the month before: not in it
    await addAttempt(tester, day("2027-02-02"), withPulses(4, { attempt_no: 2 }));
    await addAttempt(tester, day("2027-02-03"), withPulses(2, { attempt_no: 3 }));
    await addAttempt(tester, day("2027-02-03"), withPulses(7, { attempt_no: 3, level: 4 })); // another level
    await addAttempt(tester, day("2027-02-04"), withPulses(3, { attempt_no: 4, outcome: "win", first_win: true }));
    // Stored in the same batch as the win (one created_at), played after it.
    await addAttempt(tester, day("2027-02-04"), withPulses(5, { attempt_no: 5 }));
    await addAttempt(tester, day("2027-02-06"), withPulses(1, { attempt_no: 6, outcome: "win" })); // a later win
    await group(4, day("2027-02-08"));

    const out = await runRetention(pool, NOW, START);
    // The tester is alone in January and on level 4.
    expect(out).toMatchObject({ months_summed: ["2027-01", "2027-02"], unsummed: 2 });
    const rows = await totalsRows(pool);
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({
      month: "2027-02", level: 3, attempts: 9, wins: 2, first_wins: 1,
      pulses: 4 + 2 + 3 + 5 + 1 + 4, pulses_to_first_win: 9,
    });
  });

  it("pulses_to_first_win is per build: a level number of an older build never adds to a newer build's first win", async () => {
    // One tester: on 0.41.1 old level 2 is won at once; after the 0.42.0
    // renumbering the new level 2 is missed once and then won.
    const tester = await addTester();
    const withPulses = (n, over = {}) => ({ actions: { events: events("touch", n), context: context() }, level: 2, ...over });
    await addAttempt(tester, day("2027-02-02"), withPulses(4, { build: "0.41.1", outcome: "win", first_win: true }));
    await addAttempt(tester, day("2027-02-10"), withPulses(1, { build: "0.42.0", attempt_no: 1 }));
    await addAttempt(tester, day("2027-02-11"), withPulses(1, { build: "0.42.0", attempt_no: 2, outcome: "win", first_win: true }));
    await group(4, day("2027-02-12"), { level: 2, build: "0.41.1" });
    await group(4, day("2027-02-12"), { level: 2, build: "0.42.0" });

    await runRetention(pool, NOW, START);
    const rows = await totalsRows(pool);
    const old = rows.find((r) => r.build === "0.41.1");
    const fresh = rows.find((r) => r.build === "0.42.0");
    expect(old).toMatchObject({ level: 2, first_wins: 1, pulses_to_first_win: 4 });
    expect(fresh).toMatchObject({ level: 2, first_wins: 1, pulses_to_first_win: 1 + 1 });
  });

  it("deletes attempts older than three months with their turns and actions, and no younger one", async () => {
    const tester = await addTester();
    const old = await addAttempt(tester, new Date("2027-03-09T23:59:59Z"), { turns: 2 });
    const atCutoff = await addAttempt(tester, new Date("2027-03-10T00:00:00Z"), { turns: 2, attempt_no: 2 });
    const young = await addAttempt(tester, day("2027-05-20"), { turns: 2, attempt_no: 3 });
    const plain = await addAttempt(tester, day("2027-02-01"), { turns: 0, actions: null, attempt_no: 4 });

    const out = await runRetention(pool, NOW, START);
    expect(out.attempts_deleted).toBe(2);
    const left = (await pool.query("SELECT id FROM attempts")).rows.map((r) => r.id).sort();
    expect(left).toEqual([atCutoff, young].sort());
    for (const id of [old, plain]) {
      expect(await count("SELECT count(*) AS n FROM attempt_turns WHERE attempt_id = $1", [id])).toBe(0);
      expect(await count("SELECT count(*) AS n FROM attempt_actions WHERE attempt_id = $1", [id])).toBe(0);
    }
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(4);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(2);
    expect(await count("SELECT count(*) AS n FROM testers")).toBe(1);
  });

  it("never deletes an attempt whose month was not summed", async () => {
    await group(5, day("2027-02-10"), { turns: 1 });
    await group(2, day("2027-01-10"), { turns: 1 });
    // Only the deletion step, with January marked as summed and February not.
    await pool.query("INSERT INTO totals_months (month) VALUES ('2027-01')");
    expect(await deleteExpired(pool, NOW)).toEqual({ attempts_deleted: 2, testers_deleted: 0 });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(5);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(5);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(5);
  });

  it("deletes a tester with no attempts left and not seen for three months, and keeps one seen since", async () => {
    const idle = await addTester(randomUUID(), day("2027-02-01"));
    const emptied = await addTester(randomUUID(), day("2027-02-10")); // its one attempt goes in this run
    await addAttempt(emptied, day("2027-02-10"), { actions: null });
    const seen = await addTester(randomUUID(), day("2027-05-01"));
    const playing = await addTester(randomUUID(), day("2027-02-01")); // old last_seen, a young attempt
    await addAttempt(playing, day("2027-05-20"), { actions: null });
    const returned = await addTester(randomUUID(), day("2027-06-05")); // old attempt, seen since
    await addAttempt(returned, day("2027-02-10"), { actions: null });
    for (const [tester, contact] of [[idle, "a@example.com"], [seen, "b@example.com"]]) {
      const signup = randomUUID();
      await pool.query(
        "INSERT INTO signups (id, contact, contact_key, device, token_hash, tester_id) VALUES ($1, $2, $2, 'desktop', $3, $4)",
        [signup, contact, `hash-${contact}`, tester],
      );
      await pool.query("UPDATE testers SET signup_id = $1 WHERE id = $2", [signup, tester]);
    }

    const out = await runRetention(pool, NOW, START);
    expect(out).toMatchObject({ attempts_deleted: 2, testers_deleted: 2 });
    const left = (await pool.query("SELECT id FROM testers")).rows.map((r) => r.id).sort();
    expect(left).toEqual([seen, playing, returned].sort());
    // The sign-ups stay; the one of the deleted tester no longer names it.
    const signups = (await pool.query("SELECT contact, tester_id FROM signups ORDER BY contact")).rows;
    expect(signups).toEqual([
      { contact: "a@example.com", tester_id: null },
      { contact: "b@example.com", tester_id: seen },
    ]);
    // Deleted by age, not by request: the ids are not remembered as deleted.
    expect(await count("SELECT count(*) AS n FROM deleted_testers")).toBe(0);
  });

  it("folds a group of fewer than 5 testers: language, then input kind, then form", async () => {
    const at = day("2027-02-10");
    const with_ = (lang, via, form, level) => ({ level, actions: { events: events(via), context: context({ lang, form }) } });
    // Level 3: a full group, and one tester alone whatever is folded.
    await group(5, at, with_("nl", "touch", "portrait", 3));
    await group(1, at, with_("rm", "touch", "portrait", 3));
    // Level 4: folding the language is enough.
    await group(3, at, with_("nl", "touch", "portrait", 4));
    await group(2, at, with_("pl", "touch", "portrait", 4));
    // Level 5: the language, then the input kind.
    await group(3, at, with_("nl", "touch", "landscape", 5));
    await group(2, at, with_("pl", "mouse", "landscape", 5));
    // Level 6: all three.
    await group(3, at, with_("nl", "touch", "portrait", 6));
    await group(2, at, with_("pl", "key", "landscape", 6));
    // Level 7: one tester with five attempts is still one tester.
    const lone = await addTester();
    for (let i = 0; i < 5; i++) await addAttempt(lone, at, { ...with_("he", "mouse", "landscape", 7), attempt_no: i + 1 });
    // Level 8: a full group keeps its own row next to a folded one.
    await group(5, at, with_("nl", "touch", "portrait", 8));
    await group(5, at, with_("uk", "touch", "portrait", 8));
    await group(1, at, with_("ru", "touch", "portrait", 8));

    const out = await runRetention(pool, NOW, START);
    // rm on level 3, the lone tester's five on level 7, ru on level 8.
    expect(out.unsummed).toBe(1 + 5 + 1);
    const rows = await totalsRows(pool);
    expect(rows.map((r) => `${key(r)} ${r.attempts}`)).toEqual([
      "2027-02 3 0.26.0 nl touch portrait 5",
      "2027-02 4 0.26.0 other touch portrait 5",
      "2027-02 5 0.26.0 other other landscape 5",
      "2027-02 6 0.26.0 other other other 5",
      "2027-02 8 0.26.0 nl touch portrait 5",
      "2027-02 8 0.26.0 uk touch portrait 5",
    ]);
    // Everything is deleted at three months, summed or not.
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);
  });

  it("says unknown only where the attempt does not say", async () => {
    const noVia = [plan(0), { k: "pulse", t: 3, w: 1, auto: true }];
    await group(5, day("2027-02-10"), { actions: { events: noVia, context: undefined } });
    await runRetention(pool, NOW, START);
    expect((await totalsRows(pool)).map(key)).toEqual(["2027-02 3 0.26.0 unknown unknown unknown"]);
  });

  it("a row holds no tester id, no attempt id and no time finer than the month", async () => {
    const testers = await group(5, day("2027-02-10"));
    const attempts = (await pool.query("SELECT id, client_id FROM attempts")).rows;
    await runRetention(pool, NOW, START);

    const stored = (await pool.query("SELECT * FROM public_totals")).rows;
    expect(stored).toHaveLength(1);
    expect(Object.keys(stored[0]).sort()).toEqual(["build", "form", "lang", "level", "month", "n", "via"]);
    expect(stored[0].month).toBe("2027-02");
    const n = typeof stored[0].n === "string" ? JSON.parse(stored[0].n) : stored[0].n;
    const known = [...Object.keys(countersOf({ events: [] })), "pulses_to_first_win"].sort();
    expect(Object.keys(n).sort()).toEqual(known);
    const text = JSON.stringify(stored);
    for (const id of [...testers, ...attempts.flatMap((a) => [a.id, a.client_id])]) expect(text).not.toContain(id);
    expect(text).not.toMatch(/2027-02-10/);
    expect(Object.keys((await pool.query("SELECT * FROM totals_months")).rows[0]).sort()).toEqual(["month", "summed_at"]);

    const [row] = await totalsRows(pool);
    expect(Object.keys(row)).toEqual(TOTALS_COLUMNS.map(([name]) => name));
    for (const value of Object.values(row).slice(6)) expect(typeof value).toBe("number");
  });

  it("running it twice changes nothing", async () => {
    await group(5, day("2027-02-10"));
    await group(5, day("2027-03-31"));
    await runRetention(pool, NOW, START);
    const rows = await totalsRows(pool);
    expect(rows).toHaveLength(2);
    const again = await runRetention(pool, NOW, START);
    expect(again).toEqual({ months_summed: [], unsummed: 0, attempts_deleted: 0, testers_deleted: 0 });
    expect(await totalsRows(pool)).toEqual(rows);
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(5);
  });

  it("an attempt deleted by its tester before the month is summed is in no total", async () => {
    const testers = await group(6, day("2027-02-10"));
    const limits = { rateLimiter: createRateLimiter({ limit: 1e6 }), signupLimiter: createRateLimiter({ limit: 1e6 }), adminLimiter: createRateLimiter({ limit: 1e6 }) };
    const app = createApp({ pool, edgeSecret: EDGE, adminToken: "retention-admin-token", ...limits, log: () => {} });
    const res = await app.request(`/testers/${testers[0]}`, { method: "DELETE", headers: { "x-edge-secret": EDGE, "x-client-ip": "203.0.113.9" } });
    expect(res.status).toBe(204);

    await runRetention(pool, NOW, START);
    expect((await totalsRows(pool))[0]).toMatchObject({ attempts: 5 });
  });

  it("sorts the rows by month, level, build, language, input kind and form", async () => {
    await group(5, day("2027-02-10"), { level: 4 });
    await group(5, day("2027-02-10"), { build: "0.27.0" });
    await group(5, day("2027-02-10"));
    await group(5, day("2027-01-10"), { level: 9 });
    await runRetention(pool, NOW, START);
    expect((await totalsRows(pool)).map(key)).toEqual([
      "2027-01 9 0.26.0 nl touch portrait",
      "2027-02 3 0.26.0 nl touch portrait",
      "2027-02 3 0.27.0 nl touch portrait",
      "2027-02 4 0.26.0 nl touch portrait",
    ]);
  });

  it("publishes a build only when it is a version number", async () => {
    for (const build of ["0.26.0", "1.0", "12.345.678.9"]) expect(publicBuild(build)).toBe(build);
    const made = [
      "Jane Doe, 12 Mill Lane", "call +31 6 1234 5678", "https://example.com/x", "=1+1", "v0.26.0", "0.26.0-beta",
      "0.26.0 ", "0..26", "1", "1.2.3.4.5", "0.1234", "0.26.0\nx", "", null, undefined, 26,
    ];
    for (const build of made) expect(publicBuild(build)).toBe("other");

    // Five testers each for two made-up builds, two more with a third, and a real build.
    await group(5, day("2027-02-10"), { build: "Jane Doe, 12 Mill Lane" });
    await group(5, day("2027-02-10"), { build: "call +31 6 1234 5678" });
    await group(2, day("2027-02-10"), { build: "=HYPERLINK(1)" });
    await group(5, day("2027-02-10"));
    const result = await runRetention(pool, NOW, START);
    expect(result.unsummed).toBe(0);

    const rows = await totalsRows(pool);
    expect(rows.map((r) => [key(r), r.attempts])).toEqual([
      ["2027-02 3 0.26.0 nl touch portrait", 5],
      ["2027-02 3 other nl touch portrait", 12],
    ]);
    const stored = JSON.stringify((await pool.query("SELECT * FROM public_totals")).rows);
    for (const word of ["Jane", "Mill", "1234", "HYPERLINK"]) expect(stored).not.toContain(word);
  });
});
