// Route tests against an in-memory Postgres (pg-mem) through node-postgres, or
// against a real Postgres when TEST_DATABASE_URL is set (see test/db.js).

import { randomUUID } from "node:crypto";
import { afterAll, beforeEach, describe, expect, it } from "vitest";
import { createApp, MAX_BODY_BYTES, testerHash, userAgentFamily } from "../src/app.js";
import { migrate } from "../src/db.js";
import { MAX_TURNS_PER_ATTEMPT, MAX_TURNS_PER_BATCH } from "../src/schemas.js";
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
    expect(await count("SELECT count(*) AS n FROM schema_migrations")).toBe(3);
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

  it("stores no address and no tester id", async () => {
    await call("POST", "/events/count", { body: count() });
    expect(Object.keys((await rows())[0]).sort()).toEqual(["build", "day", "first_win", "level", "n", "outcome", "stars"]);
  });

  it("refuses extra keys and out-of-range values", async () => {
    const bad = [
      { tester_id: randomUUID() },
      { level: 0 },
      { level: 26 },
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

  it("sums across days and returns 25 levels", async () => {
    const res = await adminGet("/admin/counts");
    expect(res.status).toBe(200);
    const { levels } = await res.json();
    expect(levels).toHaveLength(25);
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
