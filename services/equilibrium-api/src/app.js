// The HTTP app. createApp() takes its dependencies, so tests can hand it a
// pg-mem pool and fixed secrets; src/server.js wires the real ones.
//
// Routes are mounted without the "/api" prefix: the Cloudflare Worker strips it
// and adds X-Edge-Secret and X-Client-IP before forwarding here.
//
//   GET    /health                  liveness + database check (no secret)
//   POST   /signup                  edge secret; 201 {token, already:false} | 200 {already:true}
//   DELETE /signup                  edge secret; {token} -> 204 | 404 (the sign-up and the play data of its
//                                   testers gone; their ids are not remembered as deleted)
//   POST   /testers/link            edge secret; {tester_id, token} -> 204 | 404 | 410 (tester deleted)
//   DELETE /testers/:tester_id      edge secret; -> 204 (tester, attempts, turns, actions gone; id remembered as deleted)
//   POST   /events/attempt          edge secret; batch of 1-20 attempts -> 200 {accepted}
//                                   (detailed: also turns, and events / context / waves / dropped in attempt_actions)
//   POST   /events/count            edge secret; one anonymous finished level -> 204 (adds 1 to level_counts)
//   GET    /public/totals.json      edge secret; the public totals {license, columns, rows}; a day of cache
//   GET    /public/totals.csv       edge secret; the same rows as CSV; a day of cache
//   GET    /admin/testers           Authorization: Bearer ADMIN_TOKEN; never through the Worker
//   GET    /admin/levels            Authorization: Bearer ADMIN_TOKEN; never through the Worker
//   GET    /admin/counts            Authorization: Bearer ADMIN_TOKEN; ?build= &from=YYYY-MM-DD &to=YYYY-MM-DD
//   GET    /admin/testers/:id/attempts  Authorization: Bearer ADMIN_TOKEN; never through the Worker
//   GET    /admin/attempts/:id      Authorization: Bearer ADMIN_TOKEN; never through the Worker
//                                   (:id is the attempt's id or the game's client_id)
//
// Errors are always JSON {error: "..."}: 400 bad body, 401 bad admin token,
// 403 bad edge secret, 404 unknown, 410 deleted tester, 413 body over 256 KB,
// 429 rate limited.
//
// Rate limits (all in memory, keyed by clientKey(): an IPv4 address or an IPv6 /64):
//   - every edge route: `rateLimiter`, 60 a minute per client, 3000 a minute in all;
//   - POST /signup also: `signupLimiter`, 5 per 10 minutes per client (the
//     201 / 200 answers tell whether a contact signed up, so they are rationed);
//   - admin routes: `adminLimiter`, 10 a minute per socket address, counted
//     before the token is checked, so a token cannot be guessed quickly.
//
// POST /events/count stores no tester id, no address and no time of day: the
// address is only the rate-limit key. A row of level_counts is a day, a build,
// a kind of result and a running total, so there is nothing to delete per player.
//
// "Delete my play data" is final: DELETE /testers/:id stores the SHA-256 of the
// id in deleted_testers, and a later batch or link for that id is dropped
// (POST /events/attempt answers 200 {accepted: 0}, so a queued retry stops;
// POST /testers/link answers 410; POST /signup stores the sign-up unlinked).

import { Hono } from "hono";
import { bodyLimit } from "hono/body-limit";
import { randomUUID } from "node:crypto";
import { transaction } from "./db.js";
import { toCsv } from "./measures.js";
import { TOTALS_COLUMNS, totalsRows } from "./retention.js";
import {
  attemptBatchBody,
  countBody,
  describeError,
  linkBody,
  signupBody,
  tokenBody,
  uuid,
  withZone,
} from "./schemas.js";
import { clientKey, createRateLimiter, hashToken, newToken, safeEqual } from "./security.js";

/** True for a real calendar day written YYYY-MM-DD (2026-02-31 and 0000-01-01 are not). */
function isRealDate(value) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const d = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === value && value >= "0001-01-01";
}

export const MAX_BODY_BYTES = 256 * 1024;
export const LEVEL_COUNT = 25;
/** The most attempts GET /admin/testers/:id/attempts returns (newest first). */
export const ADMIN_ATTEMPTS_MAX = 1000;
const OUTCOMES = ["win", "overload", "stasis", "incomplete"];
/** The public totals change once a month at most: the Worker and browsers may keep them a day. */
export const PUBLIC_CACHE = "public, max-age=86400";

// Postgres data errors that a body can still cause after validation (a value
// out of range, a bad date or number, a byte Postgres does not store). They are
// the client's fault: 400, so a game that resends on 5xx stops resending.
const CLIENT_DATA_ERRORS = new Set(["22003", "22007", "22008", "22021", "22P02", "22P05"]);

// The median per level. Its own query, because pg-mem (the test database) has
// no ordered-set aggregates; the tests answer it through interceptQueries.
export const LEVEL_MEDIAN_SQL =
  "SELECT level, percentile_cont(0.5) WITHIN GROUP (ORDER BY time_total) AS median FROM attempts GROUP BY level";

/** Thrown inside a transaction when a tester id was deleted; rolls it back. */
class TesterDeleted extends Error {}

/**
 * @param {object} deps
 * @param {import("pg").Pool} deps.pool
 * @param {string} deps.edgeSecret   EDGE_SECRET; empty means every write is refused
 * @param {string} deps.adminToken   ADMIN_TOKEN; empty means every admin call is refused
 * @param {ReturnType<typeof createRateLimiter>} [deps.rateLimiter]    every edge route
 * @param {ReturnType<typeof createRateLimiter>} [deps.signupLimiter]  POST /signup, in addition
 * @param {ReturnType<typeof createRateLimiter>} [deps.adminLimiter]   admin routes
 * @param {(err: unknown) => void} [deps.log]
 */
export function createApp({
  pool,
  edgeSecret,
  adminToken,
  rateLimiter = createRateLimiter({ limit: 60, windowMs: 60_000, globalLimit: 3000 }),
  signupLimiter = createRateLimiter({ limit: 5, windowMs: 10 * 60_000 }),
  adminLimiter = createRateLimiter({ limit: 10, windowMs: 60_000 }),
  log = console.error,
}) {
  const app = new Hono();

  app.onError((err, c) => {
    if (CLIENT_DATA_ERRORS.has(err?.code)) {
      return c.json({ error: "invalid request: a value is out of range" }, 400);
    }
    log(err);
    return c.json({ error: "internal error" }, 500);
  });
  app.notFound((c) => c.json({ error: "not found" }, 404));

  app.use(
    "*",
    bodyLimit({
      maxSize: MAX_BODY_BYTES,
      onError: (c) => c.json({ error: "body too large" }, 413),
    }),
  );

  // --- guards -------------------------------------------------------------

  const fromEdge = (c) => safeEqual(c.req.header("x-edge-secret") ?? "", edgeSecret);
  const edgeClient = (c) => clientKey(c.req.header("x-client-ip"));

  const edge = async (c, next) => {
    if (!fromEdge(c)) return c.json({ error: "forbidden" }, 403);
    if (!rateLimiter.take(edgeClient(c))) return c.json({ error: "too many requests" }, 429);
    await next();
  };

  const signupBudget = async (c, next) => {
    if (!signupLimiter.take(edgeClient(c))) return c.json({ error: "too many requests" }, 429);
    await next();
  };

  // The admin surface exists only on the service's own domain. A request that
  // carries the edge secret came through the public Worker: it gets the same
  // 404 as an unknown path. The budget is taken before the token is compared,
  // keyed by the socket address (behind Railway's proxy that is one budget for
  // everyone, which is the strictest reading and fine for a report script).
  const admin = async (c, next) => {
    if (fromEdge(c)) return c.json({ error: "not found" }, 404);
    if (!adminLimiter.take(clientKey(c.env?.incoming?.socket?.remoteAddress))) {
      return c.json({ error: "too many requests" }, 429);
    }
    const header = c.req.header("authorization") ?? "";
    const token = header.startsWith("Bearer ") ? header.slice(7) : "";
    if (!safeEqual(token, adminToken)) {
      return c.json({ error: "unauthorized" }, 401);
    }
    await next();
  };

  /** Parses and validates the JSON body; returns [data] or [null, response]. */
  async function readBody(c, schema) {
    let raw;
    try {
      raw = await c.req.json();
    } catch {
      return [null, c.json({ error: "invalid request: body must be JSON" }, 400)];
    }
    const parsed = schema.safeParse(raw);
    if (!parsed.success) return [null, c.json({ error: describeError(parsed.error) }, 400)];
    return [parsed.data];
  }

  // --- health ---------------------------------------------------------------

  app.get("/health", async (c) => {
    try {
      await pool.query("SELECT 1");
      return c.json({ ok: true });
    } catch (err) {
      log(err);
      return c.json({ ok: false }, 503);
    }
  });

  // --- sign-ups -------------------------------------------------------------

  app.post("/signup", edge, signupBudget, async (c) => {
    const [body, bad] = await readBody(c, signupBody);
    if (bad) return bad;
    const contactKey = body.contact.toLowerCase();
    const existing = await pool.query("SELECT id FROM signups WHERE contact_key = $1", [contactKey]);
    // Never hand out (or re-issue) a token for a contact that already signed up.
    if (existing.rows.length > 0) return c.json({ already: true }, 200);

    const token = newToken();
    const id = randomUUID();
    const store = (linkTester) =>
      transaction(pool, async (client) => {
        if (linkTester) await upsertTester(client, body.tester_id, c); // may throw TesterDeleted
        await client.query(
          `INSERT INTO signups (id, contact, contact_key, device, reader, motion, colour, token_hash, tester_id)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [id, body.contact, contactKey, body.device, body.reader, body.motion, body.colour, hashToken(token), linkTester ? body.tester_id : null],
        );
        if (linkTester) {
          await client.query("UPDATE testers SET signup_id = $1 WHERE id = $2", [id, body.tester_id]);
        }
      });
    try {
      await store(Boolean(body.tester_id)).catch((err) => {
        // A deleted tester id: keep the sign-up, but do not bring the tester back.
        if (err instanceof TesterDeleted) return store(false);
        throw err;
      });
    } catch (err) {
      if (isUniqueViolation(err)) return c.json({ already: true }, 200);
      throw err;
    }
    return c.json({ token, already: false }, 201);
  });

  app.delete("/signup", edge, async (c) => {
    const [body, bad] = await readBody(c, tokenBody);
    if (bad) return bad;
    const found = await findSignup(body.token);
    if (!found) return c.json({ error: "unknown sign-up" }, 404);
    await transaction(pool, async (client) => {
      // Leaving the test list also deletes the play data linked to the sign-up
      // (spec 15.28): of every tester that points at it, and of the tester it
      // names itself. The ids are not written to deleted_testers: the browser
      // keeps its tester id, and later play under it is stored again, unlinked.
      const linked = await client.query("SELECT id FROM testers WHERE signup_id = $1", [found.id]);
      const named = await client.query("SELECT tester_id FROM signups WHERE id = $1", [found.id]);
      const ids = new Set(linked.rows.map((r) => String(r.id)));
      if (named.rows[0]?.tester_id) ids.add(String(named.rows[0].tester_id));
      for (const id of ids) {
        // Lock the tester row first, as DELETE /testers/:tester_id does: a
        // batch for this id that is still in flight finishes before the delete
        // below, or waits for it and stores its attempts under a new row.
        await client.query("UPDATE testers SET signup_id = NULL WHERE id = $1", [id]);
        await deleteTesterData(client, id);
        await client.query("UPDATE signups SET tester_id = NULL WHERE tester_id = $1", [id]);
      }
      await client.query("DELETE FROM signups WHERE id = $1", [found.id]);
    });
    return c.body(null, 204);
  });

  // --- testers --------------------------------------------------------------

  app.post("/testers/link", edge, async (c) => {
    const [body, bad] = await readBody(c, linkBody);
    if (bad) return bad;
    const found = await findSignup(body.token);
    if (!found) return c.json({ error: "unknown sign-up" }, 404);
    try {
      await transaction(pool, async (client) => {
        await upsertTester(client, body.tester_id, c);
        await client.query("UPDATE testers SET signup_id = $1 WHERE id = $2", [found.id, body.tester_id]);
        await client.query("UPDATE signups SET tester_id = $1 WHERE id = $2", [body.tester_id, found.id]);
      });
    } catch (err) {
      if (err instanceof TesterDeleted) return c.json({ error: "tester deleted" }, 410);
      throw err;
    }
    return c.body(null, 204);
  });

  app.delete("/testers/:tester_id", edge, async (c) => {
    const id = c.req.param("tester_id");
    if (!uuid.safeParse(id).success) return c.json({ error: "invalid request: tester_id must be a uuid" }, 400);
    await transaction(pool, async (client) => {
      // Claim and lock the tester row first. A batch for this id that is still
      // in flight then either finishes before this delete (and its rows are
      // deleted below) or waits for it and finds the id in deleted_testers.
      await client.query("INSERT INTO testers (id) VALUES ($1) ON CONFLICT (id) DO NOTHING", [id]);
      await client.query("UPDATE testers SET last_seen = now() WHERE id = $1", [id]);
      await client.query(
        "INSERT INTO deleted_testers (tester_hash) VALUES ($1) ON CONFLICT (tester_hash) DO NOTHING",
        [testerHash(id)],
      );
      await client.query("UPDATE signups SET tester_id = NULL WHERE tester_id = $1", [id]);
      await deleteTesterData(client, id);
    });
    return c.body(null, 204);
  });

  // --- play events ----------------------------------------------------------

  app.post("/events/attempt", edge, async (c) => {
    const [body, bad] = await readBody(c, attemptBatchBody);
    if (bad) return bad;
    const detailed = body.detail === "detailed";
    // One copy of each client_id per batch (the first wins).
    const unique = new Map();
    for (const a of body.attempts) {
      const key = a.client_id.toLowerCase();
      if (!unique.has(key)) unique.set(key, a);
    }

    // Eight statements per batch at most, whatever its size: upsertTester (4),
    // the seen check, and one INSERT each for the attempts, all their turns and
    // all their action rows (an INSERT with no rows is not sent). The schema
    // caps the turns at 200 per batch and the events at 40,000 bytes per
    // attempt; the 256 KB body limit caps the batch.
    const store = () =>
      transaction(pool, async (client) => {
        await upsertTester(client, body.tester_id, c, body.platform);
        // An IN list rather than = ANY($1): pg-mem misses rows with ANY on a
        // unique index. At most 20 parameters either way.
        const ids = [...unique.keys()];
        const seen = await client.query(
          `SELECT client_id FROM attempts WHERE client_id IN (${ids.map((_, i) => `$${i + 1}`).join(", ")})`,
          ids,
        );
        const known = new Set(seen.rows.map((r) => String(r.client_id).toLowerCase()));
        const fresh = [...unique.entries()].filter(([key]) => !known.has(key)).map(([, a]) => a);
        if (fresh.length === 0) return 0;

        const attemptRows = [];
        const turnRows = [];
        const actionRows = [];
        for (const a of fresh) {
          const id = randomUUID();
          // first_win is NULL when the key was not sent (an older build) and
          // for an anonymous report; a loss is never a first win.
          const firstWin = detailed && a.first_win !== undefined ? a.first_win && a.outcome === "win" : null;
          attemptRows.push([
            id, a.client_id, body.tester_id, a.level, a.attempt_no, a.outcome, a.stars, a.score,
            a.turns_played, a.turns_total, a.chaos, a.hints_used, a.rewinds_used, a.lost_total,
            a.time_total, a.time_plan, a.time_replay, new Date(withZone(a.finished_at)).toISOString(),
            body.build, body.platform, body.detail, firstWin,
          ]);
          // Anonymous reports keep only the summary row: the turns are dropped.
          if (detailed && a.turns) {
            const waves = new Set();
            for (const t of a.turns) {
              if (waves.has(t.wave)) continue;
              waves.add(t.wave);
              turnRows.push([id, t.wave, JSON.stringify(t.layout), JSON.stringify(t.losses), t.collected, t.lost, t.chaos_after]);
            }
          }
          // The path of the attempt (spec 15.28), dropped like the turns when
          // anonymous. One row when any of the four keys was sent; a key that
          // was left out is NULL (an empty log sends no events).
          const actions = [a.events, a.context, a.waves, a.dropped];
          if (detailed && actions.some((value) => value !== undefined)) {
            actionRows.push([id, ...actions.map((value) => (value === undefined ? null : JSON.stringify(value)))]);
          }
        }
        await insertRows(
          client,
          `attempts (id, client_id, tester_id, level, attempt_no, outcome, stars, score,
             turns_played, turns_total, chaos, hints_used, rewinds_used, lost_total,
             time_total, time_plan, time_replay, finished_at, build, platform, detail, first_win)`,
          attemptRows,
        );
        await insertRows(client, "attempt_turns (attempt_id, wave, layout, losses, collected, lost, chaos_after)", turnRows);
        await insertRows(client, "attempt_actions (attempt_id, events, context, waves, dropped)", actionRows);
        return fresh.length;
      });
    // Two copies of one batch racing: the loser hits a unique key and rolls
    // back. Run it once more; it then skips what the winner stored.
    let accepted;
    try {
      accepted = await store().catch((err) => {
        if (isUniqueViolation(err)) return store();
        throw err;
      });
    } catch (err) {
      // The tester asked for its data to be deleted: drop the batch quietly,
      // so a retry queued before the delete stops for good.
      if (err instanceof TesterDeleted) return c.json({ accepted: 0 }, 200);
      throw err;
    }
    return c.json({ accepted }, 200);
  });

  // One finished level, anonymous. The day is the server's UTC day, taken in
  // Node (pg-mem has no AT TIME ZONE), so the game sends no clock. The upsert
  // keeps the running total in one row per key.
  app.post("/events/count", edge, async (c) => {
    const [body, bad] = await readBody(c, countBody);
    if (bad) return bad;
    await pool.query(
      `INSERT INTO level_counts (day, build, level, outcome, stars, first_win)
       VALUES ($1::date, $2, $3, $4, $5, $6)
       ON CONFLICT (day, build, level, outcome, stars, first_win)
       DO UPDATE SET n = level_counts.n + 1`,
      [new Date().toISOString().slice(0, 10), body.build, body.level, body.outcome, body.stars, body.first_win],
    );
    return c.body(null, 204);
  });

  // --- the public totals ----------------------------------------------------
  // What src/retention.js summed (spec 15.28, 4.6): counts with no tester id,
  // dedicated to the public domain. Edge routes like the rest; the Worker
  // answers repeats from its cache, so they cost this service about one read
  // a day. Before the first month is summed they answer with no rows.

  app.get("/public/totals.json", edge, async (c) => {
    const rows = await totalsRows(pool);
    c.header("Cache-Control", PUBLIC_CACHE);
    return c.json({ license: "CC0-1.0", columns: Object.fromEntries(TOTALS_COLUMNS), rows });
  });

  app.get("/public/totals.csv", edge, async (c) => {
    const rows = await totalsRows(pool);
    return c.body(toCsv(rows, TOTALS_COLUMNS.map(([name]) => name)), 200, {
      "Content-Type": "text/csv; charset=utf-8",
      "Cache-Control": PUBLIC_CACHE,
    });
  });

  // --- admin ----------------------------------------------------------------
  // Aggregated in SQL: Node receives one row per tester or per level, never
  // the attempts themselves.

  app.get("/admin/testers", admin, async (c) => {
    const { rows } = await pool.query(
      `SELECT t.id, t.first_seen, t.last_seen, t.platform, t.user_agent_family, s.contact,
              a.attempts, a.furthest, a.time_total, b.stars
       FROM testers t
       LEFT JOIN signups s ON s.id = t.signup_id
       LEFT JOIN (
         SELECT tester_id, count(*) AS attempts,
                max(CASE WHEN outcome = 'win' THEN level ELSE 0 END) AS furthest,
                sum(time_total) AS time_total
         FROM attempts GROUP BY tester_id
       ) a ON a.tester_id = t.id
       LEFT JOIN (
         SELECT tester_id, sum(best) AS stars
         FROM (SELECT tester_id, level, max(stars) AS best FROM attempts GROUP BY tester_id, level) per_level
         GROUP BY tester_id
       ) b ON b.tester_id = t.id
       ORDER BY t.last_seen DESC`,
    );
    const testers = rows.map((t) => ({
      tester_id: t.id,
      contact: t.contact ?? null,
      platform: t.platform,
      user_agent_family: t.user_agent_family,
      first_seen: t.first_seen,
      last_seen: t.last_seen,
      furthest_level_won: Number(t.furthest ?? 0),
      total_stars: Number(t.stars ?? 0),
      attempts: Number(t.attempts ?? 0),
      time_total: round(Number(t.time_total ?? 0), 1),
    }));
    return c.json({ testers });
  });

  app.get("/admin/levels", admin, async (c) => {
    const sums = OUTCOMES.map((o) => `sum(CASE WHEN outcome = '${o}' THEN 1 ELSE 0 END) AS ${o}`).join(", ");
    const counted = await pool.query(
      `SELECT level, count(*) AS attempts, count(DISTINCT tester_id) AS testers, ${sums}
       FROM attempts GROUP BY level`,
    );
    const medians = await pool.query(LEVEL_MEDIAN_SQL);
    const byLevel = new Map(counted.rows.map((r) => [Number(r.level), r]));
    const medianOf = new Map(medians.rows.map((r) => [Number(r.level), r.median]));
    const levels = [];
    for (let level = 1; level <= LEVEL_COUNT; level++) {
      const r = byLevel.get(level);
      const attempts = Number(r?.attempts ?? 0);
      const outcomes = Object.fromEntries(OUTCOMES.map((o) => [o, Number(r?.[o] ?? 0)]));
      const median = medianOf.get(level);
      levels.push({
        level,
        attempts,
        testers: Number(r?.testers ?? 0),
        wins: outcomes.win,
        win_rate: attempts ? round(outcomes.win / attempts, 3) : null,
        outcomes,
        median_time_total: median === undefined || median === null ? null : round(Number(median), 1),
      });
    }
    return c.json({ levels });
  });

  // Anonymous counts per level, summed over the days (and builds) asked for.
  app.get("/admin/counts", admin, async (c) => {
    const where = [];
    const params = [];
    const build = c.req.query("build");
    if (build !== undefined) {
      params.push(build);
      where.push(`build = $${params.length}`);
    }
    for (const [name, op] of [["from", ">="], ["to", "<="]]) {
      const value = c.req.query(name);
      if (value === undefined) continue;
      if (!isRealDate(value)) {
        return c.json({ error: `invalid request: ${name} must be YYYY-MM-DD` }, 400);
      }
      params.push(value);
      where.push(`day ${op} $${params.length}`);
    }
    const found = await pool.query(
      `SELECT level, outcome, stars, first_win, sum(n) AS n FROM level_counts
       ${where.length ? `WHERE ${where.join(" AND ")}` : ""}
       GROUP BY level, outcome, stars, first_win`,
      params,
    );
    const byLevel = new Map();
    for (let level = 1; level <= LEVEL_COUNT; level++) {
      byLevel.set(level, {
        level,
        tries: 0,
        wins: 0,
        first_wins: 0,
        outcomes: Object.fromEntries(OUTCOMES.map((o) => [o, 0])),
        stars: [0, 0, 0, 0],
      });
    }
    for (const r of found.rows) {
      const row = byLevel.get(Number(r.level));
      if (!row) continue;
      const n = Number(r.n);
      row.tries += n;
      // An outcome this code does not know counts as a try only.
      if (Object.hasOwn(row.outcomes, r.outcome)) row.outcomes[r.outcome] += n;
      row.stars[Number(r.stars)] += n;
      if (r.outcome === "win") row.wins += n;
      if (r.first_win) row.first_wins += n;
    }
    return c.json({ levels: [...byLevel.values()] });
  });

  // One tester's attempts, newest first, without their turns: the ids that
  // GET /admin/attempts/:id takes, so one call replaces many single lookups.
  app.get("/admin/testers/:id/attempts", admin, async (c) => {
    const id = c.req.param("id");
    if (!uuid.safeParse(id).success) return c.json({ error: "invalid request: id must be a uuid" }, 400);
    const { rows } = await pool.query(
      `SELECT id, client_id, level, attempt_no, outcome, stars, score, turns_played, turns_total,
              time_total, detail, finished_at
       FROM attempts WHERE tester_id = $1 ORDER BY finished_at DESC LIMIT ${ADMIN_ATTEMPTS_MAX}`,
      [id],
    );
    return c.json({ tester_id: id, attempts: rows });
  });

  // :id is the server's attempt id or the game's client_id (both uuids).
  app.get("/admin/attempts/:id", admin, async (c) => {
    const key = c.req.param("id");
    if (!uuid.safeParse(key).success) return c.json({ error: "invalid request: id must be a uuid" }, 400);
    const found = await pool.query("SELECT * FROM attempts WHERE id = $1 OR client_id = $1", [key]);
    if (found.rows.length === 0) return c.json({ error: "unknown attempt" }, 404);
    const id = found.rows[0].id;
    const turns = (
      await pool.query(
        "SELECT wave, layout, losses, collected, lost, chaos_after FROM attempt_turns WHERE attempt_id = $1 ORDER BY wave",
        [id],
      )
    ).rows;
    return c.json({ attempt: found.rows[0], turns });
  });

  // --- helpers --------------------------------------------------------------

  async function findSignup(token) {
    const r = await pool.query("SELECT id FROM signups WHERE token_hash = $1", [hashToken(token)]);
    return r.rows[0] ?? null;
  }

  return app;
}

/**
 * Deletes everything stored under one tester id: its attempt_actions,
 * attempt_turns and attempts rows and the testers row, in that order, inside
 * the caller's transaction. Explicit (not only ON DELETE CASCADE), so the
 * order is clear and nothing depends on the foreign keys being present. It
 * does not touch signups or deleted_testers: the caller decides those.
 */
export async function deleteTesterData(client, testerId) {
  const own = "(SELECT id FROM attempts WHERE tester_id = $1)";
  await client.query(`DELETE FROM attempt_actions WHERE attempt_id IN ${own}`, [testerId]);
  await client.query(`DELETE FROM attempt_turns WHERE attempt_id IN ${own}`, [testerId]);
  await client.query("DELETE FROM attempts WHERE tester_id = $1", [testerId]);
  await client.query("DELETE FROM testers WHERE id = $1", [testerId]);
}

/** SHA-256 of a tester id in its canonical (lower-case) form; what deleted_testers stores. */
export function testerHash(id) {
  return hashToken(String(id).toLowerCase());
}

/**
 * Creates the tester row on first sight, or touches last_seen (which also locks
 * the row until the transaction ends). Throws TesterDeleted when the id is in
 * deleted_testers, which rolls the whole transaction back. It looks twice:
 * before writing anything (the usual case: nothing to undo), and again after
 * the lock, for a delete that committed while this transaction waited on it;
 * see DELETE /testers/:tester_id.
 */
async function upsertTester(client, id, c, platform = null) {
  await refuseDeleted(client, id);
  const family = userAgentFamily(c.req.header("user-agent") ?? "");
  await client.query(
    "INSERT INTO testers (id, platform, user_agent_family) VALUES ($1, $2, $3) ON CONFLICT (id) DO NOTHING",
    [id, platform, family],
  );
  await client.query(
    "UPDATE testers SET last_seen = now(), platform = COALESCE($2, platform), user_agent_family = COALESCE($3, user_agent_family) WHERE id = $1",
    [id, platform, family],
  );
  await refuseDeleted(client, id);
}

async function refuseDeleted(client, id) {
  const gone = await client.query("SELECT 1 FROM deleted_testers WHERE tester_hash = $1", [testerHash(id)]);
  if (gone.rows.length > 0) throw new TesterDeleted();
}

/** One multi-row INSERT: `target` is "table (columns)", rows an array of equal-length arrays. */
async function insertRows(client, target, rows) {
  if (rows.length === 0) return;
  const params = [];
  const tuples = rows.map((row) => {
    const marks = row.map((value) => {
      params.push(value);
      return `$${params.length}`;
    });
    return `(${marks.join(", ")})`;
  });
  await client.query(`INSERT INTO ${target} VALUES ${tuples.join(", ")}`, params);
}

/** A coarse browser family; the full User-Agent string is never stored. */
export function userAgentFamily(ua) {
  if (!ua) return null;
  const mobile = /Mobi|Android|iPhone|iPad/.test(ua) ? " mobile" : "";
  let name = "other";
  if (/Edg\//.test(ua)) name = "edge";
  else if (/Firefox\//.test(ua)) name = "firefox";
  else if (/Chrome\/|CriOS\//.test(ua)) name = "chrome";
  else if (/Safari\//.test(ua)) name = "safari";
  return name + mobile;
}

function isUniqueViolation(err) {
  return err?.code === "23505" || /duplicate key|unique constraint/i.test(String(err?.message ?? ""));
}

function round(n, digits) {
  const f = 10 ** digits;
  return Math.round(n * f) / f;
}
