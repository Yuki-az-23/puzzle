// Route tests against an in-memory Postgres (pg-mem) through node-postgres.

import { randomUUID } from "node:crypto";
import { newDb } from "pg-mem";
import { beforeEach, describe, expect, it } from "vitest";
import { createApp, MAX_BODY_BYTES, userAgentFamily } from "../src/app.js";
import { migrate } from "../src/db.js";
import { createRateLimiter, hashToken, safeEqual } from "../src/security.js";

const EDGE = "edge-secret-for-tests";
const ADMIN = "admin-token-for-tests";

let pool;
let app;
let limiter;

beforeEach(async () => {
  const db = newDb();
  const { Pool } = db.adapters.createPg();
  pool = new Pool();
  await migrate(pool);
  limiter = createRateLimiter({ limit: 1000 });
  app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, rateLimiter: limiter, log: () => {} });
});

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
      { type: "divider", cell: [3, 0], extra: { note: "x" } },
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

  it("reduces a user agent to a family", () => {
    expect(userAgentFamily("Mozilla/5.0 (Macintosh) AppleWebKit Chrome/130 Safari/537")).toBe("chrome");
    expect(userAgentFamily("Mozilla/5.0 (iPhone) AppleWebKit Version/18 Mobile Safari/604")).toBe("safari mobile");
    expect(userAgentFamily("")).toBe(null);
  });
});

describe("migrations", () => {
  it("run once and are skipped on the next boot", async () => {
    expect(await migrate(pool)).toEqual([]);
    expect(await count("SELECT count(*) AS n FROM schema_migrations")).toBe(1);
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
  it("deletes the sign-up and unlinks its testers", async () => {
    const tester = randomUUID();
    const { token } = await (await call("POST", "/signup", { body: signup({ tester_id: tester }) })).json();
    const res = await call("DELETE", "/signup", { body: { token } });
    expect(res.status).toBe(204);
    expect(await count("SELECT count(*) AS n FROM signups")).toBe(0);
    const t = (await pool.query("SELECT signup_id FROM testers WHERE id = $1", [tester])).rows[0];
    expect(t.signup_id).toBe(null);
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
    "level 26": batch(randomUUID(), [attempt({ level: 26 })]),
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
  };
  for (const [name, body] of Object.entries(invalid)) {
    it(`rejects ${name} with 400 {error} and stores nothing`, async () => {
      const res = await call("POST", "/events/attempt", { body });
      expect(res.status).toBe(400);
      expect(typeof (await res.json()).error).toBe("string");
      expect(await count("SELECT count(*) AS n FROM attempts")).toBe(0);
    });
  }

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

  it("is 204 for an unknown tester and 400 for a bad id", async () => {
    expect((await call("DELETE", `/testers/${randomUUID()}`)).status).toBe(204);
    expect((await call("DELETE", "/testers/123")).status).toBe(400);
  });
});

describe("admin", () => {
  it("requires the bearer token on every route", async () => {
    for (const path of ["/admin/testers", "/admin/levels", `/admin/attempts/${randomUUID()}`]) {
      expect((await adminGet(path, null)).status).toBe(401);
      expect((await adminGet(path, "wrong")).status).toBe(401);
      expect((await app.request(path, { headers: { authorization: ADMIN } })).status).toBe(401);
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
    expect(levels).toHaveLength(25);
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

  it("GET /admin/attempts/:id answers 404 and 400", async () => {
    expect((await adminGet(`/admin/attempts/${randomUUID()}`)).status).toBe(404);
    expect((await adminGet("/admin/attempts/abc")).status).toBe(400);
  });
});

describe("unknown routes", () => {
  it("answer 404 {error}", async () => {
    const res = await app.request("/nope");
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: "not found" });
  });
});
