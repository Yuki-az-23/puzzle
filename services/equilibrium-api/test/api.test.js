// Route tests against an in-memory Postgres (pg-mem) through node-postgres, or
// against a real Postgres when TEST_DATABASE_URL is set (see test/db.js).

import { randomUUID } from "node:crypto";
import { afterAll, beforeEach, describe, expect, it } from "vitest";
import { createApp, MAX_BODY_BYTES, testerHash, userAgentFamily } from "../src/app.js";
import { migrate } from "../src/db.js";
import { TOTALS_COLUMNS } from "../src/retention.js";
import { EVENT_KINDS, MAX_EVENTS, MAX_EVENTS_BYTES, MAX_TURNS_PER_ATTEMPT, MAX_TURNS_PER_BATCH } from "../src/schemas.js";
import { clientKey, createRateLimiter, hashToken, safeEqual, usableSecret } from "../src/security.js";
import { closeAll, freshPool } from "./db.js";

const EDGE = "edge-secret-for-tests";
const ADMIN = "admin-token-for-tests";

let pool;
let app;

/** Limiters that never refuse, so only the tests about limits see a 429. */
const generous = () => ({
  rateLimiter: createRateLimiter({ limit: 1e6 }),
  signupLimiter: createRateLimiter({ limit: 1e6 }),
  adminLimiter: createRateLimiter({ limit: 1e6 }),
});

beforeEach(async () => {
  pool = await freshPool();
  app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, ...generous(), log: () => {} });
});

afterAll(closeAll);

function call(method, path, { body, headers = {}, edge = EDGE, raw } = {}) {
  const h = { "content-type": "application/json", "x-client-ip": "203.0.113.7", ...headers };
  if (edge !== null) h["x-edge-secret"] = edge;
  return app.request(path, {
    method,
    headers: h,
    body: raw !== undefined ? raw : body === undefined ? undefined : JSON.stringify(body),
  });
}

function adminGet(path, token = ADMIN) {
  return app.request(path, { headers: token === null ? {} : { authorization: `Bearer ${token}` } });
}

const signup = (over = {}) => ({
  contact: "tester@example.com",
  device: "desktop",
  reader: false,
  motion: true,
  colour: false,
  ...over,
});

function turn(wave, over = {}) {
  return {
    wave,
    layout: [
      { type: "adder", cell: [1, 2], dir: 0 },
      { type: "divider", cell: [3, 0], extra: { charge: 2, locked: true } },
    ],
    collected: 4,
    lost: 1,
    chaos_after: 42.5,
    losses: [{ reason: "off_grid", cell: [5, 1], count: 1 }],
    ...over,
  };
}

function attempt(over = {}) {
  return {
    client_id: randomUUID(),
    level: 3,
    attempt_no: 1,
    outcome: "win",
    stars: 2,
    score: 120,
    turns_played: 2,
    turns_total: 3,
    chaos: null,
    hints_used: 0,
    rewinds_used: 1,
    lost_total: 1,
    time_total: 61.5,
    time_plan: 40,
    time_replay: 21.5,
    finished_at: "2026-11-19T10:00:00Z",
    turns: [turn(1), turn(2)],
    ...over,
  };
}

/** The start of a short visit: a wave is planned, an operator placed, the pulse fired. */
const events = () => [
  { k: "plan", t: 0, w: 1 },
  { k: "select", t: 1.5, w: 1, via: "touch", op: "adder" },
  { k: "place", t: 2, w: 1, via: "touch", op: "adder", cell: [1, 2], dir: 0 },
  { k: "pulse", t: 4.5, w: 1, via: "touch", auto: false },
];

/** One event of every kind, with every optional key set. */
const everyKind = () => [
  { k: "plan", t: 0, w: 1 },
  { k: "restart", t: 0.5, w: 1, via: "key" },
  { k: "select", t: 1, w: 1, via: "key", op: "divider" },
  { k: "pick", t: 1, w: 1, via: "mouse", cell: [0, 0] },
  { k: "clear", t: 1, w: 1, via: "mouse", how: "secondary" },
  { k: "place", t: 1.5, w: 1, via: "touch", op: "multiplier", cell: [2, 3], dir: 3 },
  { k: "move", t: 2, w: 1, via: "touch", op: "multiplier", from: [2, 3], cell: [2, 4] },
  { k: "rotate", t: 2, w: 1, via: "key", cell: [2, 4], dir: 1 },
  { k: "remove", t: 2.5, w: 1, via: "touch", cell: [2, 4], how: "hold" },
  { k: "remove", t: 2.5, w: 1, cell: [2, 4] },
  { k: "remove", t: 2.5, w: 1, via: "touch", cell: [2, 4], how: "cycle" },
  { k: "refuse", t: 3, w: 1, via: "touch", what: "place", why: "blocked", on: "observer", cell: [5, 5] },
  { k: "refuse", t: 3, w: 1, what: "select", why: "no_stock" },
  { k: "press", t: 3, w: 1, via: "touch", on: "emitter", cell: [0, 1], how: "tap" },
  { k: "pulse", t: 3.5, w: 1, auto: true },
  { k: "skip", t: 4, w: 1, via: "key", step: 12, steps: 40 },
  { k: "hint", t: 5, w: 2, via: "key", tier: 2 },
  { k: "hint_close", t: 6, w: 2, by: "auto" },
  { k: "rewind", t: 7, w: 2, via: "key", to: 1 },
  { k: "rewind_refuse", t: 7, w: 1, via: "key", why: "first_wave" },
  { k: "tut_open", t: 8, w: 1, again: true },
  { k: "tut_step", t: 8.5, w: 1, via: "key", step: 0 },
  { k: "tut_close", t: 9, w: 1, via: "key", skipped: true },
  { k: "marks", t: 9, w: 1, via: "mouse", on: false },
  { k: "lang", t: 9.5, w: 1, code: "uk" },
  { k: "flip", t: 9.5, w: 1, form: "portrait" },
  { k: "leave", t: 86400, w: 0, via: "touch", to: "menu" },
];

const context = (over = {}) => ({
  lang: "nl",
  form: "landscape",
  compact: false,
  font_scale: 1.5,
  touch_only: false,
  reduced_motion: true,
  timer: "long",
  tutorial: "opened",
  ...over,
});

const waves = () => [{ wave: 1, plan: 12.5, replay: 6, auto: false }];

/** attempt() with the action keys of a detailed attempt under the new terms. */
const actionAttempt = (over = {}) =>
  attempt({ first_win: true, events: events(), context: context(), waves: waves(), ...over });

function batch(testerId, attempts, over = {}) {
  return { tester_id: testerId, build: "0.9.0-test", platform: "web", detail: "detailed", attempts, ...over };
}

const count = async (sql, params = []) => Number((await pool.query(sql, params)).rows[0].n);

// ---------------------------------------------------------------------------

describe("security helpers", () => {
  it("compares secrets and fails closed on an empty expected value", () => {
    expect(safeEqual("abc", "abc")).toBe(true);
    expect(safeEqual("abc", "abd")).toBe(false);
    expect(safeEqual("abc", "abcd")).toBe(false);
    expect(safeEqual("", "")).toBe(false);
    expect(safeEqual(undefined, "abc")).toBe(false);
  });

  it("rate limiter counts per key and resets after the window", () => {
    let t = 0;
    const rl = createRateLimiter({ limit: 2, windowMs: 1000, now: () => t });
    expect([rl.take("a"), rl.take("a"), rl.take("a"), rl.take("b")]).toEqual([true, true, false, true]);
    t = 1000;
    expect(rl.take("a")).toBe(true);
  });

  it("accepts only secrets of 32 characters or more", () => {
    expect(usableSecret("x".repeat(32))).toBe("x".repeat(32));
    expect(usableSecret("x".repeat(31))).toBe("");
    expect(usableSecret("dev")).toBe("");
    expect(usableSecret(undefined)).toBe("");
  });

  it("keys IPv4 whole and IPv6 by its /64", () => {
    expect(clientKey("203.0.113.7")).toBe("203.0.113.7");
    expect(clientKey("::ffff:203.0.113.7")).toBe("203.0.113.7");
    expect(clientKey("2001:db8:1:2:aaaa::1")).toBe("2001:db8:1:2::/64");
    expect(clientKey("2001:0DB8:0001:0002:ffff:ffff:ffff:ffff")).toBe("2001:db8:1:2::/64");
    expect(clientKey("[2001:db8:1:2::9]")).toBe("2001:db8:1:2::/64");
    expect(clientKey("fe80::1%en0")).toBe("fe80:0:0:0::/64");
    expect(clientKey("2001:db8:1:3::1")).not.toBe(clientKey("2001:db8:1:2::1"));
    expect(clientKey("not an ip")).toBe("unknown");
    expect(clientKey(undefined)).toBe("unknown");
  });

  it("rate limiter holds a bounded number of keys", () => {
    let t = 0;
    const rl = createRateLimiter({ limit: 5, windowMs: 1000, maxKeys: 100, now: () => t });
    for (let i = 0; i < 1000; i++) rl.take(`k${i}`);
    expect(rl.size).toBe(100);
    t = 1000; // all expired: the next take sweeps them
    rl.take("fresh");
    expect(rl.size).toBe(1);
  });

  it("rate limiter enforces a global ceiling", () => {
    let t = 0;
    const rl = createRateLimiter({ limit: 10, windowMs: 1000, globalLimit: 3, now: () => t });
    expect([rl.take("a"), rl.take("b"), rl.take("c"), rl.take("d")]).toEqual([true, true, true, false]);
    t = 1000;
    expect(rl.take("d")).toBe(true);
  });

  it("reduces a user agent to a family", () => {
    expect(userAgentFamily("Mozilla/5.0 (Macintosh) AppleWebKit Chrome/130 Safari/537")).toBe("chrome");
    expect(userAgentFamily("Mozilla/5.0 (iPhone) AppleWebKit Version/18 Mobile Safari/604")).toBe("safari mobile");
    expect(userAgentFamily("")).toBe(null);
  });
});

describe("migrations", () => {
  it("run once and are skipped on the next boot", async () => {
    expect(await migrate(pool)).toEqual([]);
    expect(await count("SELECT count(*) AS n FROM schema_migrations")).toBe(8);
  });
});

describe("GET /health", () => {
  it("answers without any secret", async () => {
    const res = await app.request("/health");
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true });
  });
});

describe("edge secret", () => {
  const writes = [
    ["POST", "/signup", signup()],
    ["DELETE", "/signup", { token: "x".repeat(43) }],
    ["POST", "/testers/link", { tester_id: randomUUID(), token: "x".repeat(43) }],
    ["DELETE", `/testers/${randomUUID()}`, undefined],
    ["POST", "/events/attempt", batch(randomUUID(), [attempt()])],
  ];

  for (const [method, path, body] of writes) {
    it(`${method} ${path.split("/").slice(0, 2).join("/")} refuses a missing or wrong secret`, async () => {
      expect((await call(method, path, { body, edge: null })).status).toBe(403);
      expect((await call(method, path, { body, edge: "wrong" })).status).toBe(403);
    });
  }

  it("refuses every write when EDGE_SECRET is empty", async () => {
    app = createApp({ pool, edgeSecret: "", adminToken: ADMIN, log: () => {} });
    expect((await call("POST", "/signup", { body: signup(), edge: "" })).status).toBe(403);
  });

  it("checks the secret before the body", async () => {
    const res = await call("POST", "/signup", { raw: "not json", edge: "wrong" });
    expect(res.status).toBe(403);
  });
});

describe("rate limit", () => {
  it("returns 429 per client IP over the limit", async () => {
    app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, rateLimiter: createRateLimiter({ limit: 2 }), log: () => {} });
    const ip = { "x-client-ip": "198.51.100.1" };
    expect((await call("POST", "/signup", { body: signup({ contact: "a" }), headers: ip })).status).toBe(201);
    expect((await call("POST", "/signup", { body: signup({ contact: "b" }), headers: ip })).status).toBe(201);
    const third = await call("POST", "/signup", { body: signup({ contact: "c" }), headers: ip });
    expect(third.status).toBe(429);
    expect(await third.json()).toEqual({ error: "too many requests" });
    const other = await call("POST", "/signup", { body: signup({ contact: "d" }), headers: { "x-client-ip": "198.51.100.2" } });
    expect(other.status).toBe(201);
  });

  it("counts every address of one IPv6 /64 as one client", async () => {
    app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, ...generous(), rateLimiter: createRateLimiter({ limit: 2 }), log: () => {} });
    const codes = [];
    for (const host of ["1", "2", "3"]) {
      const res = await call("DELETE", `/testers/${randomUUID()}`, { headers: { "x-client-ip": `2001:db8:5:6::${host}` } });
      codes.push(res.status);
    }
    expect(codes).toEqual([204, 204, 429]);
  });

  it("gives POST /signup its own budget of 5 per 10 minutes", async () => {
    app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, rateLimiter: createRateLimiter({ limit: 1000 }), log: () => {} });
    const codes = [];
    for (let i = 0; i < 6; i++) codes.push((await call("POST", "/signup", { body: signup({ contact: `c${i}` }) })).status);
    expect(codes).toEqual([201, 201, 201, 201, 201, 429]);
    // Other routes keep the general budget.
    expect((await call("DELETE", `/testers/${randomUUID()}`)).status).toBe(204);
  });
});

describe("POST /signup", () => {
  it("creates a sign-up, returns a token once and stores only its hash", async () => {
    const res = await call("POST", "/signup", { body: signup() });
    expect(res.status).toBe(201);
    const body = await res.json();
    expect(body.already).toBe(false);
    expect(body.token).toMatch(/^[A-Za-z0-9_-]{32,}$/);
    const row = (await pool.query("SELECT * FROM signups")).rows[0];
    expect(row.token_hash).toBe(hashToken(body.token));
    expect(JSON.stringify(row)).not.toContain(body.token);
    expect(row).toMatchObject({ contact: "tester@example.com", device: "desktop", reader: false, motion: true, colour: false });
  });

  it("answers an existing contact with already:true and no token", async () => {
    await call("POST", "/signup", { body: signup() });
    const res = await call("POST", "/signup", { body: signup({ contact: "  Tester@Example.com " }) });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ already: true });
    expect(await count("SELECT count(*) AS n FROM signups")).toBe(1);
  });

  it("links the tester id it is given", async () => {
    const tester = randomUUID();
    const res = await call("POST", "/signup", { body: signup({ tester_id: tester }) });
    expect(res.status).toBe(201);
    const t = (await pool.query("SELECT signup_id FROM testers WHERE id = $1", [tester])).rows[0];
    const s = (await pool.query("SELECT id, tester_id FROM signups")).rows[0];
    expect(t.signup_id).toBe(s.id);
    expect(s.tester_id).toBe(tester);
  });

  const invalid = {
    "empty contact": signup({ contact: "   " }),
    "long contact": signup({ contact: "x".repeat(121) }),
    "unknown device": signup({ device: "tablet" }),
    "reader not bool": signup({ reader: "yes" }),
    "missing colour": (({ colour, ...rest }) => rest)(signup()),
    "bad tester id": signup({ tester_id: "not-a-uuid" }),
  };
  for (const [name, body] of Object.entries(invalid)) {
    it(`rejects ${name} with 400 {error}`, async () => {
      const res = await call("POST", "/signup", { body });
      expect(res.status).toBe(400);
      expect(typeof (await res.json()).error).toBe("string");
    });
  }

  it("rejects a body that is not JSON", async () => {
    const res = await call("POST", "/signup", { raw: "{nope" });
    expect(res.status).toBe(400);
    expect((await res.json()).error).toMatch(/JSON/);
  });
});

describe("DELETE /signup", () => {
  it("deletes the sign-up and its tester", async () => {
    const tester = randomUUID();
    const { token } = await (await call("POST", "/signup", { body: signup({ tester_id: tester }) })).json();
    const res = await call("DELETE", "/signup", { body: { token } });
    expect(res.status).toBe(204);
    expect(await count("SELECT count(*) AS n FROM signups")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM testers")).toBe(0);
  });

  it("deletes a sign-up that no tester is linked to", async () => {
    const { token } = await (await call("POST", "/signup", { body: signup() })).json();
    await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt()]) });
    expect((await call("DELETE", "/signup", { body: { token } })).status).toBe(204);
    expect(await count("SELECT count(*) AS n FROM signups")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(1);
  });

  it("also deletes the play data of the tester linked to that sign-up", async () => {
    const { token } = await (await call("POST", "/signup", { body: signup() })).json();
    const tester = randomUUID();
    const other = randomUUID();
    expect((await call("POST", "/testers/link", { body: { tester_id: tester, token } })).status).toBe(204);
    await call("POST", "/events/attempt", { body: batch(tester, [actionAttempt()]) });
    await call("POST", "/events/attempt", { body: batch(other, [actionAttempt()]) });

    expect((await call("DELETE", "/signup", { body: { token } })).status).toBe(204);
    expect(await count("SELECT count(*) AS n FROM signups")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM testers WHERE id = $1", [tester])).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempts WHERE tester_id = $1", [tester])).toBe(0);
    // What is left belongs to the tester that never signed up.
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(1);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(2);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(1);
    expect(await count("SELECT count(*) AS n FROM testers")).toBe(1);
    // The id is not remembered as deleted: later play is stored again, unlinked.
    expect(await count("SELECT count(*) AS n FROM deleted_testers")).toBe(0);
    const later = await call("POST", "/events/attempt", { body: batch(tester, [actionAttempt()]) });
    expect(later.status).toBe(200);
    expect(await later.json()).toEqual({ accepted: 1 });
    expect((await pool.query("SELECT signup_id FROM testers WHERE id = $1", [tester])).rows[0].signup_id).toBe(null);
  });

  it("deletes the play data of a tester the sign-up itself named", async () => {
    const tester = randomUUID();
    const { token } = await (await call("POST", "/signup", { body: signup({ tester_id: tester }) })).json();
    await call("POST", "/events/attempt", { body: batch(tester, [actionAttempt()]) });
    // The tester row no longer points at the sign-up; signups.tester_id still names it.
    await pool.query("UPDATE testers SET signup_id = NULL WHERE id = $1", [tester]);

    expect((await call("DELETE", "/signup", { body: { token } })).status).toBe(204);
    for (const table of ["signups", "testers", "attempts", "attempt_turns", "attempt_actions", "deleted_testers"]) {
      expect(await count(`SELECT count(*) AS n FROM ${table}`), table).toBe(0);
    }
  });

  it("answers 404 for an unknown token and 400 without one", async () => {
    expect((await call("DELETE", "/signup", { body: { token: "y".repeat(43) } })).status).toBe(404);
    expect((await call("DELETE", "/signup", { body: {} })).status).toBe(400);
  });
});

describe("POST /testers/link", () => {
  it("attaches the sign-up to a tester, creating the tester if new", async () => {
    const { token } = await (await call("POST", "/signup", { body: signup() })).json();
    const tester = randomUUID();
    const res = await call("POST", "/testers/link", { body: { tester_id: tester, token } });
    expect(res.status).toBe(204);
    const s = (await pool.query("SELECT id, tester_id FROM signups")).rows[0];
    const t = (await pool.query("SELECT signup_id FROM testers WHERE id = $1", [tester])).rows[0];
    expect(s.tester_id).toBe(tester);
    expect(t.signup_id).toBe(s.id);
  });

  it("answers 404 for an unknown token and 400 for a bad tester id", async () => {
    expect((await call("POST", "/testers/link", { body: { tester_id: randomUUID(), token: "z".repeat(43) } })).status).toBe(404);
    expect((await call("POST", "/testers/link", { body: { tester_id: "1", token: "z".repeat(43) } })).status).toBe(400);
  });
});

describe("POST /events/attempt", () => {
  it("stores attempts and their turns when detailed", async () => {
    const tester = randomUUID();
    const res = await call("POST", "/events/attempt", {
      body: batch(tester, [attempt(), attempt({ level: 4, outcome: "overload", stars: 0 })]),
      headers: { "user-agent": "Mozilla/5.0 Firefox/130" },
    });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ accepted: 2 });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(2);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(4);
    const t = (await pool.query("SELECT platform, user_agent_family FROM testers WHERE id = $1", [tester])).rows[0];
    expect(t).toEqual({ platform: "web", user_agent_family: "firefox" });
    const turnRow = (await pool.query("SELECT layout, losses FROM attempt_turns WHERE wave = 1 LIMIT 1")).rows[0];
    expect(turnRow.layout[0]).toEqual({ type: "adder", cell: [1, 2], dir: 0 });
    expect(turnRow.losses).toEqual([{ reason: "off_grid", cell: [5, 1], count: 1 }]);
  });

  it("drops the turns of an anonymous report", async () => {
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt()], { detail: "anonymous" }) });
    expect(await res.json()).toEqual({ accepted: 1 });
    expect(await count("SELECT count(*) AS n FROM attempts WHERE detail = 'anonymous'")).toBe(1);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(0);
  });

  it("ignores a resent client_id (idempotent)", async () => {
    const tester = randomUUID();
    const a = attempt();
    expect(await (await call("POST", "/events/attempt", { body: batch(tester, [a]) })).json()).toEqual({ accepted: 1 });
    const again = await call("POST", "/events/attempt", { body: batch(tester, [a, attempt({ level: 5 })]) });
    expect(await again.json()).toEqual({ accepted: 1 });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(2);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(4);
  });

  it("accepts a finished_at without a zone as UTC and a null chaos", async () => {
    const res = await call("POST", "/events/attempt", {
      body: batch(randomUUID(), [attempt({ finished_at: "2026-11-19T10:00:00", chaos: null, turns: undefined })]),
    });
    expect(res.status).toBe(200);
    const row = (await pool.query("SELECT finished_at, chaos FROM attempts")).rows[0];
    expect(new Date(row.finished_at).toISOString()).toBe("2026-11-19T10:00:00.000Z");
    expect(row.chaos).toBe(null);
  });

  const invalid = {
    "no attempts": batch(randomUUID(), []),
    "21 attempts": batch(randomUUID(), Array.from({ length: 21 }, () => attempt())),
    "level 65": batch(randomUUID(), [attempt({ level: 65 })]),
    "level 0": batch(randomUUID(), [attempt({ level: 0 })]),
    "stars 4": batch(randomUUID(), [attempt({ stars: 4 })]),
    "attempt_no 0": batch(randomUUID(), [attempt({ attempt_no: 0 })]),
    "unknown outcome": batch(randomUUID(), [attempt({ outcome: "lost" })]),
    "bad client_id": batch(randomUUID(), [attempt({ client_id: "abc" })]),
    "bad finished_at": batch(randomUUID(), [attempt({ finished_at: "yesterday" })]),
    "negative time": batch(randomUUID(), [attempt({ time_total: -1 })]),
    "unknown operator": batch(randomUUID(), [attempt({ turns: [turn(1, { layout: [{ type: "adder2", cell: [0, 0] }] })] })]),
    "bad cell": batch(randomUUID(), [attempt({ turns: [turn(1, { layout: [{ type: "adder", cell: [0] }] })] })]),
    "not web": batch(randomUUID(), [attempt()], { platform: "desktop" }),
    "unknown detail": batch(randomUUID(), [attempt()], { detail: "full" }),
    "long build": batch(randomUUID(), [attempt()], { build: "b".repeat(41) }),
    "bad tester id": batch("nope", [attempt()]),
    "year 0000": batch(randomUUID(), [attempt({ finished_at: "0000-01-01T00:00:00Z" })]),
    "year 1999": batch(randomUUID(), [attempt({ finished_at: "1999-12-31T23:59:59Z" })]),
    "offset into 1999": batch(randomUUID(), [attempt({ finished_at: "2000-01-01T00:30:00+01:00" })]),
    "February 30": batch(randomUUID(), [attempt({ finished_at: "2026-02-30T00:00:00Z" })]),
    "month 13": batch(randomUUID(), [attempt({ finished_at: "2026-13-01T00:00:00Z" })]),
    "hour 24": batch(randomUUID(), [attempt({ finished_at: "2026-11-19T24:00:00Z" })]),
    "too many turns in one attempt": batch(randomUUID(), [
      attempt({ turns: Array.from({ length: MAX_TURNS_PER_ATTEMPT + 1 }, (_, i) => turn(i)) }),
    ]),
    "too many turns in the batch": batch(
      randomUUID(),
      Array.from({ length: 11 }, () => attempt({ turns: Array.from({ length: 19 }, (_, i) => turn(i)) })),
    ),
    "a string in extra": batch(randomUUID(), [
      attempt({ turns: [turn(1, { layout: [{ type: "adder", cell: [0, 0], extra: { note: "x" } }] })] }),
    ]),
    "nesting in extra": batch(randomUUID(), [
      attempt({ turns: [turn(1, { layout: [{ type: "adder", cell: [0, 0], extra: { deep: { a: 1 } } }] })] }),
    ]),
    "9 keys in extra": batch(randomUUID(), [
      attempt({
        turns: [
          turn(1, {
            layout: [{ type: "adder", cell: [0, 0], extra: Object.fromEntries(Array.from({ length: 9 }, (_, i) => [`k${i}`, i])) }],
          }),
        ],
      }),
    ]),
    "a bad key in extra": batch(randomUUID(), [
      attempt({ turns: [turn(1, { layout: [{ type: "adder", cell: [0, 0], extra: { "Your Email": 1 } }] })] }),
    ]),
    "a NUL in a loss reason": batch(randomUUID(), [
      attempt({ turns: [turn(1, { losses: [{ reason: "a\u0000b", cell: null, count: 1 }] })] }),
    ]),
    "a NUL in the build": batch(randomUUID(), [attempt()], { build: "1.0\u0000" }),
  };
  for (const [name, body] of Object.entries(invalid)) {
    it(`rejects ${name} with 400 {error} and stores nothing`, async () => {
      const res = await call("POST", "/events/attempt", { body });
      expect(res.status).toBe(400);
      expect(typeof (await res.json()).error).toBe("string");
      expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);
    });
  }

  it("accepts a date-time with an offset and stores the moment in UTC", async () => {
    const res = await call("POST", "/events/attempt", {
      body: batch(randomUUID(), [attempt({ finished_at: "2026-11-19T12:00:00+02:00", turns: undefined })]),
    });
    expect(res.status).toBe(200);
    const row = (await pool.query("SELECT finished_at FROM attempts")).rows[0];
    expect(new Date(row.finished_at).toISOString()).toBe("2026-11-19T10:00:00.000Z");
  });

  it("stores a full batch (20 attempts, 200 turns) with a few statements", async () => {
    const statements = [];
    const connect = pool.connect.bind(pool);
    // Only transaction() calls connect() without a callback; pg's own
    // pool.query passes one and is left alone.
    pool.connect = async (...args) => {
      if (args.length) return connect(...args);
      const client = await connect();
      const query = client.query.bind(client);
      client.query = (...args) => {
        statements.push(String(args[0]).trim().split(/\s+/)[0]);
        return query(...args);
      };
      return client;
    };
    const attempts = Array.from({ length: 20 }, () => attempt({ turns: Array.from({ length: 10 }, (_, i) => turn(i)) }));
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), attempts) });
    const during = [...statements];
    expect(await res.json()).toEqual({ accepted: 20 });
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(MAX_TURNS_PER_BATCH);
    // BEGIN, deleted check, tester insert + update, deleted check, seen check,
    // 2 inserts, COMMIT: the same 9 for any batch size.
    expect(during).toEqual(["BEGIN", "SELECT", "INSERT", "UPDATE", "SELECT", "SELECT", "INSERT", "INSERT", "COMMIT"]);
  });

  it("stores one copy of a client_id sent twice in one batch", async () => {
    const a = attempt();
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [a, { ...a, level: 9 }]) });
    expect(await res.json()).toEqual({ accepted: 1 });
    expect((await pool.query("SELECT level FROM attempts")).rows).toEqual([{ level: 3 }]);
  });

  it("stores a flat extra of numbers and booleans", async () => {
    await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt({ turns: [turn(1)] })]) });
    const row = (await pool.query("SELECT layout FROM attempt_turns")).rows[0];
    expect(row.layout[1].extra).toEqual({ charge: 2, locked: true });
  });

  it("stores events, context, waves, dropped and first_win of a detailed attempt", async () => {
    const a = actionAttempt({ dropped: { press: 3, refuse: 1 } });
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [a]) });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ accepted: 1 });
    const rows = (await pool.query("SELECT attempt_id, events, context, waves, dropped FROM attempt_actions")).rows;
    expect(rows.length).toBe(1);
    expect(rows[0].events).toEqual(events());
    expect(rows[0].context.lang).toBe("nl");
    expect(rows[0].waves).toEqual(waves());
    expect(rows[0].dropped).toEqual({ press: 3, refuse: 1 });
    const stored = (await pool.query("SELECT id, first_win FROM attempts")).rows[0];
    expect(stored.first_win).toBe(true);
    expect(rows[0].attempt_id).toBe(stored.id);
  });

  it("takes one event of every kind", async () => {
    const list = everyKind();
    expect([...new Set(list.map((e) => e.k))].sort()).toEqual([...EVENT_KINDS].sort());
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt({ events: list })]) });
    expect(res.status).toBe(200);
    expect((await pool.query("SELECT events FROM attempt_actions")).rows[0].events).toEqual(list);
  });

  it("drops the action keys of an anonymous report", async () => {
    const a = actionAttempt({ dropped: { press: 3 } });
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [a], { detail: "anonymous" }) });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ accepted: 1 });
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(0);
    expect((await pool.query("SELECT first_win FROM attempts")).rows[0].first_win).toBe(null);
  });

  it("still takes an attempt without any of the new keys", async () => {
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt()]) });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ accepted: 1 });
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(2);
    expect((await pool.query("SELECT first_win FROM attempts")).rows[0].first_win).toBe(null);
  });

  it("refuses an unknown event code, an unknown key inside an event and a text where an enum belongs", async () => {
    const bad = [
      { k: "dance", t: 0, w: 1 },
      { k: "plan", t: 0, w: 1, note: "hi" },
      { k: "refuse", t: 0, w: 1, what: "place", why: "because I said so" },
      { k: "plan", t: 0, w: 1, via: "pen" },
      { k: "lang", t: 0, w: 1, code: "de" },
      { k: "place", t: 0, w: 1, op: "adder", cell: [1, 2], dir: 4 },
      { k: "place", t: 0, w: 1, op: "adder", cell: [1, 2] },
      { k: "plan", t: 0, w: 21 },
    ];
    for (const event of bad) {
      const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt({ events: [event] })]) });
      expect(res.status, JSON.stringify(event)).toBe(400);
      expect(typeof (await res.json()).error).toBe("string");
    }
    const others = [
      { context: context({ lang: "de" }) },
      { context: context({ window: "1280x720" }) },
      { context: { lang: "nl" } },
      { waves: [{ wave: 1, plan: 1, replay: 1, auto: false, note: "hi" }] },
      { waves: Array.from({ length: 21 }, (_, i) => ({ wave: i + 1, plan: 1, replay: 1, auto: false })) },
      { dropped: { dance: 1 } },
      { dropped: { press: 0 } },
      { first_win: "yes" },
    ];
    for (const over of others) {
      const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt(over)]) });
      expect(res.status, JSON.stringify(over).slice(0, 80)).toBe(400);
    }
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);
  });

  it("refuses a t that is not a half second, more than 2000 events, and events over 40000 bytes", async () => {
    const send = (list) => call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt({ events: list })]) });
    for (const t of [0.25, 1.1, -0.5, 86400.5]) {
      expect((await send([{ k: "plan", t, w: 1 }])).status, `t ${t}`).toBe(400);
    }

    const tooMany = await send(Array.from({ length: MAX_EVENTS + 1 }, () => ({ k: "plan", t: 0, w: 1 })));
    expect(tooMany.status).toBe(400);
    expect((await tooMany.json()).error).toMatch(/2000/);

    // Long events: fewer than 2000 of them pass 40000 bytes.
    const long = { k: "refuse", t: 86400, w: 20, via: "touch", what: "place", why: "nothing_selected", on: "operator", cell: [-1000, -1000] };
    // n events take n * (length + 1) + 1 bytes: a comma between them, two brackets.
    const n = Math.floor((MAX_EVENTS_BYTES - 1) / (JSON.stringify(long).length + 1));
    expect(n + 1).toBeLessThan(MAX_EVENTS);
    const tooBig = await send(Array.from({ length: n + 1 }, () => long));
    expect(tooBig.status).toBe(400);
    expect((await tooBig.json()).error).toMatch(/40000 bytes/);
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);

    // The most that fits is stored.
    const fits = await send(Array.from({ length: n }, () => long));
    expect(fits.status).toBe(200);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(1);
  });

  it("stores first_win false when the outcome is not win", async () => {
    const lost = attempt({ outcome: "overload", stars: 0, first_win: true });
    const notFirst = attempt({ first_win: false });
    await call("POST", "/events/attempt", { body: batch(randomUUID(), [lost, notFirst]) });
    const rows = (await pool.query("SELECT outcome, first_win FROM attempts ORDER BY outcome")).rows;
    expect(rows).toEqual([
      { outcome: "overload", first_win: false },
      { outcome: "win", first_win: false },
    ]);
  });

  it("stores a detailed attempt that has context and waves but no events", async () => {
    const quiet = attempt({ context: context(), waves: waves() });
    const res = await call("POST", "/events/attempt", { body: batch(randomUUID(), [quiet, actionAttempt(), attempt()]) });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ accepted: 3 });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(3);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(2);
    const row = (
      await pool.query(
        "SELECT x.events, x.context, x.waves, x.dropped FROM attempt_actions x JOIN attempts a ON a.id = x.attempt_id WHERE a.client_id = $1",
        [quiet.client_id],
      )
    ).rows[0];
    expect(row.events).toBe(null);
    expect(row.dropped).toBe(null);
    expect(row.context.lang).toBe("nl");
    expect(row.waves).toEqual(waves());
  });

  it("rejects a body over 256 KB with 413", async () => {
    const big = batch(randomUUID(), [attempt({ turns: [turn(1, { losses: [] })] })]);
    const raw = JSON.stringify({ ...big, padding: "p".repeat(MAX_BODY_BYTES) });
    const res = await call("POST", "/events/attempt", { raw });
    expect(res.status).toBe(413);
    expect(await res.json()).toEqual({ error: "body too large" });
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);
  });
});

describe("DELETE /testers/:tester_id", () => {
  it("deletes the tester, its attempts and turns, and unlinks its sign-up", async () => {
    const tester = randomUUID();
    const other = randomUUID();
    await call("POST", "/signup", { body: signup({ tester_id: tester }) });
    await call("POST", "/events/attempt", { body: batch(tester, [attempt(), attempt()]) });
    await call("POST", "/events/attempt", { body: batch(other, [attempt()]) });

    const res = await call("DELETE", `/testers/${tester}`);
    expect(res.status).toBe(204);
    expect(await count("SELECT count(*) AS n FROM testers WHERE id = $1", [tester])).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempts WHERE tester_id = $1", [tester])).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(1);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(2);
    expect((await pool.query("SELECT tester_id FROM signups")).rows[0].tester_id).toBe(null);
  });

  it("leaves no attempt_actions row behind", async () => {
    const tester = randomUUID();
    const other = randomUUID();
    await call("POST", "/events/attempt", { body: batch(tester, [actionAttempt(), actionAttempt()]) });
    await call("POST", "/events/attempt", { body: batch(other, [actionAttempt()]) });
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(3);

    expect((await call("DELETE", `/testers/${tester}`)).status).toBe(204);
    expect(await count("SELECT count(*) AS n FROM testers WHERE id = $1", [tester])).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempts WHERE tester_id = $1", [tester])).toBe(0);
    // Only the other tester's rows are left in the two tables without a tester column.
    const left = "(SELECT id FROM attempts WHERE tester_id = $1)";
    expect(await count(`SELECT count(*) AS n FROM attempt_turns WHERE attempt_id NOT IN ${left}`, [other])).toBe(0);
    expect(await count(`SELECT count(*) AS n FROM attempt_actions WHERE attempt_id NOT IN ${left}`, [other])).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempt_actions")).toBe(1);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(2);
  });

  it("is 204 for an unknown tester and 400 for a bad id", async () => {
    expect((await call("DELETE", `/testers/${randomUUID()}`)).status).toBe(204);
    expect((await call("DELETE", "/testers/123")).status).toBe(400);
  });

  it("remembers only the hash of a deleted id, and a second delete is fine", async () => {
    const tester = randomUUID();
    expect((await call("DELETE", `/testers/${tester}`)).status).toBe(204);
    expect((await call("DELETE", `/testers/${tester.toUpperCase()}`)).status).toBe(204);
    const rows = (await pool.query("SELECT tester_hash FROM deleted_testers")).rows;
    expect(rows).toEqual([{ tester_hash: testerHash(tester) }]);
    expect(JSON.stringify(rows)).not.toContain(tester);
  });

  it("drops a batch that arrives after the delete, and does not bring the tester back", async () => {
    const tester = randomUUID();
    await call("POST", "/events/attempt", { body: batch(tester, [attempt()]) });
    await call("DELETE", `/testers/${tester}`);
    const late = await call("POST", "/events/attempt", { body: batch(tester.toUpperCase(), [attempt()]) });
    expect(late.status).toBe(200);
    expect(await late.json()).toEqual({ accepted: 0 });
    expect(await count("SELECT count(*) AS n FROM testers")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);
    expect(await count("SELECT count(*) AS n FROM attempt_turns")).toBe(0);
  });

  it("refuses to link a deleted tester (410) and keeps a new sign-up unlinked", async () => {
    const tester = randomUUID();
    await call("DELETE", `/testers/${tester}`);
    const res = await call("POST", "/signup", { body: signup({ tester_id: tester }) });
    expect(res.status).toBe(201);
    const { token } = await res.json();
    expect((await pool.query("SELECT tester_id FROM signups")).rows[0].tester_id).toBe(null);
    const link = await call("POST", "/testers/link", { body: { tester_id: tester, token } });
    expect(link.status).toBe(410);
    expect(await link.json()).toEqual({ error: "tester deleted" });
    expect(await count("SELECT count(*) AS n FROM testers")).toBe(0);
  });
});

describe("database data errors", () => {
  for (const code of ["22008", "22007", "22003", "22P05", "22021"]) {
    it(`answers Postgres error ${code} with 400, not 500`, async () => {
      const failing = {
        query: async () => {
          throw Object.assign(new Error("date/time field value out of range"), { code });
        },
      };
      app = createApp({ pool: failing, edgeSecret: EDGE, adminToken: ADMIN, ...generous(), log: () => {} });
      const res = await call("POST", "/signup", { body: signup() });
      expect(res.status).toBe(400);
      expect(typeof (await res.json()).error).toBe("string");
    });
  }

  it("still answers other database errors with 500", async () => {
    const failing = { query: async () => Promise.reject(Object.assign(new Error("boom"), { code: "57P01" })) };
    app = createApp({ pool: failing, edgeSecret: EDGE, adminToken: ADMIN, ...generous(), log: () => {} });
    expect((await call("POST", "/signup", { body: signup() })).status).toBe(500);
  });
});

describe("admin", () => {
  it("requires the bearer token on every route", async () => {
    for (const path of ["/admin/testers", "/admin/levels", `/admin/attempts/${randomUUID()}`, `/admin/testers/${randomUUID()}/attempts`]) {
      expect((await adminGet(path, null)).status).toBe(401);
      expect((await adminGet(path, "wrong")).status).toBe(401);
      expect((await app.request(path, { headers: { authorization: ADMIN } })).status).toBe(401);
    }
  });

  it("rations attempts before checking the token (10 a minute by default)", async () => {
    app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, log: () => {} });
    const codes = [];
    for (let i = 0; i < 11; i++) codes.push((await adminGet("/admin/levels", `guess-${i}`)).status);
    expect(codes.slice(0, 10)).toEqual(Array(10).fill(401));
    expect(codes[10]).toBe(429);
    // The right token is rationed too once the budget is spent.
    expect((await adminGet("/admin/levels")).status).toBe(429);
  });

  it("does not exist through the Worker (a request with the edge secret gets 404)", async () => {
    for (const path of ["/admin/testers", "/admin/levels", `/admin/attempts/${randomUUID()}`, `/admin/testers/${randomUUID()}/attempts`]) {
      const res = await app.request(path, { headers: { authorization: `Bearer ${ADMIN}`, "x-edge-secret": EDGE } });
      expect(res.status).toBe(404);
      expect(await res.json()).toEqual({ error: "not found" });
    }
  });

  it("refuses everything when ADMIN_TOKEN is empty", async () => {
    app = createApp({ pool, edgeSecret: EDGE, adminToken: "", log: () => {} });
    expect((await adminGet("/admin/levels", "")).status).toBe(401);
  });

  it("GET /admin/testers sums progress per tester", async () => {
    const a = randomUUID();
    const b = randomUUID();
    await call("POST", "/signup", { body: signup({ tester_id: a }) });
    await call("POST", "/events/attempt", {
      body: batch(a, [
        attempt({ level: 1, stars: 2, time_total: 10 }),
        attempt({ level: 1, stars: 3, time_total: 20, attempt_no: 2 }),
        attempt({ level: 2, stars: 1, time_total: 30 }),
        attempt({ level: 3, stars: 0, outcome: "stasis", time_total: 5 }),
      ]),
    });
    await call("POST", "/events/attempt", { body: batch(b, [attempt({ level: 1, outcome: "overload", stars: 0 })]) });

    const res = await adminGet("/admin/testers");
    expect(res.status).toBe(200);
    const { testers } = await res.json();
    const ta = testers.find((t) => t.tester_id === a);
    const tb = testers.find((t) => t.tester_id === b);
    expect(ta).toMatchObject({
      contact: "tester@example.com",
      furthest_level_won: 2,
      total_stars: 4,
      attempts: 4,
      time_total: 65,
      platform: "web",
    });
    expect(tb).toMatchObject({ contact: null, furthest_level_won: 0, total_stars: 0, attempts: 1 });
  });

  it("GET /admin/levels gives a row per level with outcomes and median time", async () => {
    const a = randomUUID();
    const b = randomUUID();
    await call("POST", "/events/attempt", {
      body: batch(a, [
        attempt({ level: 1, time_total: 10 }),
        attempt({ level: 1, outcome: "overload", stars: 0, time_total: 30 }),
      ]),
    });
    await call("POST", "/events/attempt", {
      body: batch(b, [attempt({ level: 1, outcome: "stasis", stars: 0, time_total: 20 }), attempt({ level: 1, time_total: 50 })]),
    });
    const { levels } = await (await adminGet("/admin/levels")).json();
    expect(levels).toHaveLength(64);
    expect(levels[0]).toEqual({
      level: 1,
      attempts: 4,
      testers: 2,
      wins: 2,
      win_rate: 0.5,
      outcomes: { win: 2, overload: 1, stasis: 1, incomplete: 0 },
      median_time_total: 25,
    });
    expect(levels[1]).toMatchObject({ level: 2, attempts: 0, win_rate: null, median_time_total: null });
  });

  it("GET /admin/attempts/:id returns the attempt and its turns in wave order", async () => {
    const tester = randomUUID();
    const a = attempt({ turns: [turn(2), turn(1)] });
    await call("POST", "/events/attempt", { body: batch(tester, [a]) });
    const id = (await pool.query("SELECT id FROM attempts")).rows[0].id;
    const res = await adminGet(`/admin/attempts/${id}`);
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.attempt).toMatchObject({ id, client_id: a.client_id, level: 3, outcome: "win", detail: "detailed" });
    expect(body.turns.map((t) => t.wave)).toEqual([1, 2]);
    expect(body.turns[0]).toMatchObject({ collected: 4, lost: 1, chaos_after: 42.5 });
  });

  it("GET /admin/attempts/:id also takes the game's client_id", async () => {
    const a = attempt({ turns: [turn(1)] });
    await call("POST", "/events/attempt", { body: batch(randomUUID(), [a]) });
    const res = await adminGet(`/admin/attempts/${a.client_id}`);
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.attempt).toMatchObject({ client_id: a.client_id });
    expect(body.turns.map((t) => t.wave)).toEqual([1]);
  });

  it("GET /admin/testers/:id/attempts lists one tester's attempts, newest first, with their ids", async () => {
    const tester = randomUUID();
    const older = attempt({ level: 1, finished_at: "2026-11-01T10:00:00Z" });
    const newer = attempt({ level: 2, stars: 1, finished_at: "2026-11-02T10:00:00Z" });
    await call("POST", "/events/attempt", { body: batch(tester, [older, newer]) });
    await call("POST", "/events/attempt", { body: batch(randomUUID(), [attempt()]) });
    const res = await adminGet(`/admin/testers/${tester}/attempts`);
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.tester_id).toBe(tester);
    expect(body.attempts.map((a) => a.client_id)).toEqual([newer.client_id, older.client_id]);
    expect(body.attempts[0]).toMatchObject({ level: 2, stars: 1, outcome: "win" });
    expect(body.attempts[0]).not.toHaveProperty("turns");
    // Each listed id opens the attempt.
    expect((await adminGet(`/admin/attempts/${body.attempts[1].id}`)).status).toBe(200);
    expect((await (await adminGet(`/admin/testers/${randomUUID()}/attempts`)).json()).attempts).toEqual([]);
    expect((await adminGet("/admin/testers/abc/attempts")).status).toBe(400);
  });

  it("GET /admin/attempts/:id answers 404 and 400", async () => {
    expect((await adminGet(`/admin/attempts/${randomUUID()}`)).status).toBe(404);
    expect((await adminGet("/admin/attempts/abc")).status).toBe(400);
  });
});

describe("GET /public/totals", () => {
  const names = TOTALS_COLUMNS.map(([name]) => name);
  const DAY = "public, max-age=86400";

  it("answers with no rows before anything is summed", async () => {
    const res = await call("GET", "/public/totals.json");
    expect(res.status).toBe(200);
    expect(res.headers.get("cache-control")).toBe(DAY);
    expect(await res.json()).toEqual({ license: "CC0-1.0", columns: Object.fromEntries(TOTALS_COLUMNS), rows: [] });
    const csv = await call("GET", "/public/totals.csv");
    expect(csv.status).toBe(200);
    expect(await csv.text()).toBe(`${names.join(",")}\r\n`);
  });

  it("GET /public/totals.json and .csv give the rows, CC0, with a day of cache", async () => {
    const n = { attempts: 6, wins: 2, first_wins: 1, pulses: 14, ev: { plan: 9, pulse: 14 }, refuse_why: { occupied: 3 }, on: { emitter: 2 }, pulses_to_first_win: 7 };
    for (const [month, lang] of [["2027-02", "nl"], ["2027-01", "other"]]) {
      await pool.query(
        "INSERT INTO public_totals (month, level, build, lang, via, form, n) VALUES ($1, 3, '0.26.0', $2, 'touch', 'portrait', $3)",
        [month, lang, JSON.stringify(n)],
      );
    }
    const res = await call("GET", "/public/totals.json");
    expect(res.status).toBe(200);
    expect(res.headers.get("content-type")).toMatch(/^application\/json/);
    expect(res.headers.get("cache-control")).toBe(DAY);
    const body = await res.json();
    expect(body.license).toBe("CC0-1.0");
    expect(Object.keys(body.columns)).toEqual(names);
    expect(body.rows).toHaveLength(2);
    expect(Object.keys(body.rows[0])).toEqual(names);
    expect(body.rows[0]).toMatchObject({ month: "2027-01", level: 3, build: "0.26.0", lang: "other", via: "touch", form: "portrait" });
    expect(body.rows[1]).toMatchObject({
      month: "2027-02", lang: "nl", attempts: 6, wins: 2, first_wins: 1, pulses: 14,
      ev_plan: 9, ev_pulse: 14, ev_skip: 0, refuse_occupied: 3, refuse_locked: 0, on_emitter: 2, pulses_to_first_win: 7,
    });

    const csv = await call("GET", "/public/totals.csv");
    expect(csv.status).toBe(200);
    expect(csv.headers.get("content-type")).toBe("text/csv; charset=utf-8");
    expect(csv.headers.get("cache-control")).toBe(DAY);
    const lines = (await csv.text()).split("\r\n");
    expect(lines[0]).toBe(names.join(","));
    expect(lines[1].startsWith("2027-01,3,0.26.0,other,touch,portrait,6,2,1,")).toBe(true);
    expect(lines).toHaveLength(4); // header, two rows, the end of the last line
  });

  it("is an edge route: the secret and the rate limit, and no cache on a refusal", async () => {
    const res = await call("GET", "/public/totals.json", { edge: null });
    expect(res.status).toBe(403);
    expect(res.headers.get("cache-control")).toBe(null);
    expect((await call("GET", "/public/totals.csv", { edge: "wrong" })).status).toBe(403);
    expect((await call("GET", "/public/other")).status).toBe(404);
  });
});

describe("unknown routes", () => {
  it("answer 404 {error}", async () => {
    const res = await app.request("/nope");
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: "not found" });
  });
});

describe("POST /events/count", () => {
  const count = (over = {}) => ({ level: 3, outcome: "win", stars: 2, first_win: false, build: "t1", ...over });
  const rows = async () => (await pool.query("SELECT * FROM level_counts")).rows;

  it("adds one to the day's total", async () => {
    expect((await call("POST", "/events/count", { body: count() })).status).toBe(204);
    expect((await call("POST", "/events/count", { body: count() })).status).toBe(204);
    const found = await rows();
    expect(found).toHaveLength(1);
    expect(found[0]).toMatchObject({ level: 3, outcome: "win", stars: 2, first_win: false, build: "t1", n: 2 });
    expect(new Date(found[0].day).toISOString().slice(0, 10)).toBe(new Date().toISOString().slice(0, 10));
  });

  it("keeps different fields apart", async () => {
    await call("POST", "/events/count", { body: count({ stars: 2 }) });
    await call("POST", "/events/count", { body: count({ stars: 3 }) });
    expect(await rows()).toHaveLength(2);
  });

  it("accepts the last level, 64 (spec 15.40)", async () => {
    const res = await call("POST", "/events/count", { body: count({ level: 64 }) });
    expect(res.status).toBe(204);
    expect((await rows())[0].level).toBe(64);
  });

  it("stores no address and no tester id", async () => {
    await call("POST", "/events/count", { body: count() });
    expect(Object.keys((await rows())[0]).sort()).toEqual(["build", "day", "first_win", "level", "n", "outcome", "stars"]);
  });

  it("refuses extra keys and out-of-range values", async () => {
    const bad = [
      { tester_id: randomUUID() },
      { level: 0 },
      { level: 65 },
      { stars: 4 },
      { outcome: "lost" },
      { first_win: "yes" },
      { build: "" },
      { outcome: "overload", first_win: true },
      { outcome: "incomplete", first_win: true },
    ];
    for (const over of bad) {
      const res = await call("POST", "/events/count", { body: count(over) });
      expect(res.status, JSON.stringify(over)).toBe(400);
    }
    expect((await pool.query("SELECT count(*) AS n FROM level_counts")).rows[0].n).toEqual(0);
  });

  it("takes first_win true on a win, and any stars on a loss", async () => {
    expect((await call("POST", "/events/count", { body: count({ first_win: true }) })).status).toBe(204);
    expect((await call("POST", "/events/count", { body: count({ outcome: "overload", stars: 1 }) })).status).toBe(204);
  });

  it("needs the edge secret", async () => {
    expect((await call("POST", "/events/count", { body: count(), edge: null })).status).toBe(403);
    expect((await call("POST", "/events/count", { body: count(), edge: "wrong" })).status).toBe(403);
    expect(await rows()).toHaveLength(0);
  });

  it("is rate limited", async () => {
    app = createApp({
      pool, edgeSecret: EDGE, adminToken: ADMIN, ...generous(),
      rateLimiter: createRateLimiter({ limit: 1, windowMs: 60_000 }), log: () => {},
    });
    expect((await call("POST", "/events/count", { body: count() })).status).toBe(204);
    expect((await call("POST", "/events/count", { body: count() })).status).toBe(429);
    const found = await rows();
    expect(found).toHaveLength(1);
    expect(found[0].n).toBe(1);
  });
});

describe("GET /admin/counts", () => {
  const seed = (day, build, level, outcome, stars, first_win, n) =>
    pool.query("INSERT INTO level_counts (day, build, level, outcome, stars, first_win, n) VALUES ($1, $2, $3, $4, $5, $6, $7)", [
      day, build, level, outcome, stars, first_win, n,
    ]);

  beforeEach(async () => {
    await seed("2026-11-18", "a", 1, "win", 3, true, 2);
    await seed("2026-11-19", "a", 1, "win", 3, false, 1);
    await seed("2026-11-19", "a", 1, "overload", 0, false, 4);
    await seed("2026-11-19", "b", 1, "win", 1, false, 5);
    await seed("2026-11-19", "a", 2, "stasis", 0, false, 1);
  });

  it("sums across days and returns 64 levels", async () => {
    const res = await adminGet("/admin/counts");
    expect(res.status).toBe(200);
    const { levels } = await res.json();
    expect(levels).toHaveLength(64);
    expect(levels[0]).toEqual({
      level: 1, tries: 12, wins: 8, first_wins: 2,
      outcomes: { win: 8, overload: 4, stasis: 0, incomplete: 0 },
      stars: [4, 5, 0, 3],
    });
    expect(levels[1]).toMatchObject({ level: 2, tries: 1, wins: 0, outcomes: { stasis: 1 } });
    expect(levels[2]).toEqual({
      level: 3, tries: 0, wins: 0, first_wins: 0,
      outcomes: { win: 0, overload: 0, stasis: 0, incomplete: 0 }, stars: [0, 0, 0, 0],
    });
  });

  it("filters by build and by day", async () => {
    const byBuild = (await (await adminGet("/admin/counts?build=b")).json()).levels;
    expect(byBuild[0]).toMatchObject({ tries: 5, wins: 5, stars: [0, 5, 0, 0] });
    const byDay = (await (await adminGet("/admin/counts?from=2026-11-19&to=2026-11-19")).json()).levels;
    expect(byDay[0]).toMatchObject({ tries: 10, first_wins: 0 });
    const early = (await (await adminGet("/admin/counts?to=2026-11-18")).json()).levels;
    expect(early[0]).toMatchObject({ tries: 2, first_wins: 2 });
  });

  it("refuses a bad date", async () => {
    expect((await adminGet("/admin/counts?from=yesterday")).status).toBe(400);
  });

  it("refuses a date that is not on the calendar", async () => {
    for (const q of ["from=2026-02-31", "to=2026-13-01", "from=0000-01-01", "to=2026-04-31"]) {
      expect((await adminGet(`/admin/counts?${q}`)).status, q).toBe(400);
    }
    expect((await adminGet("/admin/counts?from=2028-02-29")).status).toBe(200);
  });

  it("counts an unknown stored outcome as a try only", async () => {
    await seed("2026-11-19", "a", 4, "weird", 0, false, 3);
    const { levels } = await (await adminGet("/admin/counts")).json();
    expect(levels[3]).toEqual({
      level: 4, tries: 3, wins: 0, first_wins: 0,
      outcomes: { win: 0, overload: 0, stasis: 0, incomplete: 0 }, stars: [3, 0, 0, 0],
    });
  });

  it("needs the admin token and does not exist through the Worker", async () => {
    expect((await adminGet("/admin/counts", null)).status).toBe(401);
    const res = await app.request("/admin/counts", { headers: { authorization: `Bearer ${ADMIN}`, "x-edge-secret": EDGE } });
    expect(res.status).toBe(404);
  });
});
