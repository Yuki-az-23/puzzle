// The HTTP app. createApp() takes its dependencies, so tests can hand it a
// pg-mem pool and fixed secrets; src/server.js wires the real ones.
//
// Routes are mounted without the "/api" prefix: the Cloudflare Worker strips it
// and adds X-Edge-Secret and X-Client-IP before forwarding here.
//
//   GET    /health                  liveness + database check (no secret)
//   POST   /signup                  edge secret; 201 {token, already:false} | 200 {already:true}
//   DELETE /signup                  edge secret; {token} -> 204 | 404
//   POST   /testers/link            edge secret; {tester_id, token} -> 204 | 404
//   DELETE /testers/:tester_id      edge secret; -> 204 (tester, attempts, turns gone)
//   POST   /events/attempt          edge secret; batch of 1-20 attempts -> 200 {accepted}
//   GET    /admin/testers           Authorization: Bearer ADMIN_TOKEN
//   GET    /admin/levels            Authorization: Bearer ADMIN_TOKEN
//   GET    /admin/attempts/:id      Authorization: Bearer ADMIN_TOKEN
//
// Errors are always JSON {error: "..."}: 400 bad body, 401 bad admin token,
// 403 bad edge secret, 404 unknown, 413 body over 256 KB, 429 rate limited.

import { Hono } from "hono";
import { bodyLimit } from "hono/body-limit";
import { randomUUID } from "node:crypto";
import { transaction } from "./db.js";
import {
  attemptBatchBody,
  describeError,
  linkBody,
  signupBody,
  tokenBody,
  uuid,
  withZone,
} from "./schemas.js";
import { createRateLimiter, hashToken, newToken, safeEqual } from "./security.js";

export const MAX_BODY_BYTES = 256 * 1024;
export const LEVEL_COUNT = 25;
const OUTCOMES = ["win", "overload", "stasis", "incomplete"];

/**
 * @param {object} deps
 * @param {import("pg").Pool} deps.pool
 * @param {string} deps.edgeSecret   EDGE_SECRET; empty means every write is refused
 * @param {string} deps.adminToken   ADMIN_TOKEN; empty means every admin call is refused
 * @param {ReturnType<typeof createRateLimiter>} [deps.rateLimiter]
 * @param {(err: unknown) => void} [deps.log]
 */
export function createApp({ pool, edgeSecret, adminToken, rateLimiter = createRateLimiter(), log = console.error }) {
  const app = new Hono();

  app.onError((err, c) => {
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

  const edge = async (c, next) => {
    if (!safeEqual(c.req.header("x-edge-secret") ?? "", edgeSecret)) {
      return c.json({ error: "forbidden" }, 403);
    }
    const ip = c.req.header("x-client-ip") || "unknown";
    if (!rateLimiter.take(ip)) {
      return c.json({ error: "too many requests" }, 429);
    }
    await next();
  };

  const admin = async (c, next) => {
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

  app.post("/signup", edge, async (c) => {
    const [body, bad] = await readBody(c, signupBody);
    if (bad) return bad;
    const contactKey = body.contact.toLowerCase();
    const existing = await pool.query("SELECT id FROM signups WHERE contact_key = $1", [contactKey]);
    // Never hand out (or re-issue) a token for a contact that already signed up.
    if (existing.rows.length > 0) return c.json({ already: true }, 200);

    const token = newToken();
    const id = randomUUID();
    try {
      await transaction(pool, async (client) => {
        await client.query(
          `INSERT INTO signups (id, contact, contact_key, device, reader, motion, colour, token_hash, tester_id)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [id, body.contact, contactKey, body.device, body.reader, body.motion, body.colour, hashToken(token), body.tester_id ?? null],
        );
        if (body.tester_id) {
          await upsertTester(client, body.tester_id, c);
          await client.query("UPDATE testers SET signup_id = $1 WHERE id = $2", [id, body.tester_id]);
        }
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
      await client.query("UPDATE testers SET signup_id = NULL WHERE signup_id = $1", [found.id]);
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
    await transaction(pool, async (client) => {
      await upsertTester(client, body.tester_id, c);
      await client.query("UPDATE testers SET signup_id = $1 WHERE id = $2", [found.id, body.tester_id]);
      await client.query("UPDATE signups SET tester_id = $1 WHERE id = $2", [body.tester_id, found.id]);
    });
    return c.body(null, 204);
  });

  app.delete("/testers/:tester_id", edge, async (c) => {
    const id = c.req.param("tester_id");
    if (!uuid.safeParse(id).success) return c.json({ error: "invalid request: tester_id must be a uuid" }, 400);
    // Deleted explicitly (not only by ON DELETE CASCADE) so the order is clear
    // and nothing depends on the foreign keys being present.
    await transaction(pool, async (client) => {
      await client.query(
        "DELETE FROM attempt_turns WHERE attempt_id IN (SELECT id FROM attempts WHERE tester_id = $1)",
        [id],
      );
      await client.query("DELETE FROM attempts WHERE tester_id = $1", [id]);
      await client.query("UPDATE signups SET tester_id = NULL WHERE tester_id = $1", [id]);
      await client.query("DELETE FROM testers WHERE id = $1", [id]);
    });
    return c.body(null, 204);
  });

  // --- play events ----------------------------------------------------------

  app.post("/events/attempt", edge, async (c) => {
    const [body, bad] = await readBody(c, attemptBatchBody);
    if (bad) return bad;
    const detailed = body.detail === "detailed";
    const store = () => transaction(pool, async (client) => {
      await upsertTester(client, body.tester_id, c, body.platform);
      let count = 0;
      for (const a of body.attempts) {
        const seen = await client.query("SELECT 1 FROM attempts WHERE client_id = $1", [a.client_id]);
        if (seen.rows.length > 0) continue; // a resent attempt: already stored
        const id = randomUUID();
        await client.query(
          `INSERT INTO attempts (id, client_id, tester_id, level, attempt_no, outcome, stars, score,
             turns_played, turns_total, chaos, hints_used, rewinds_used, lost_total,
             time_total, time_plan, time_replay, finished_at, build, platform, detail)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21)`,
          [
            id, a.client_id, body.tester_id, a.level, a.attempt_no, a.outcome, a.stars, a.score,
            a.turns_played, a.turns_total, a.chaos, a.hints_used, a.rewinds_used, a.lost_total,
            a.time_total, a.time_plan, a.time_replay, new Date(withZone(a.finished_at)).toISOString(),
            body.build, body.platform, body.detail,
          ],
        );
        // Anonymous reports keep only the summary row: the turns are dropped.
        if (detailed && a.turns) {
          const waves = new Set();
          for (const t of a.turns) {
            if (waves.has(t.wave)) continue;
            waves.add(t.wave);
            await client.query(
              `INSERT INTO attempt_turns (attempt_id, wave, layout, losses, collected, lost, chaos_after)
               VALUES ($1, $2, $3, $4, $5, $6, $7)`,
              [id, t.wave, JSON.stringify(t.layout), JSON.stringify(t.losses), t.collected, t.lost, t.chaos_after],
            );
          }
        }
        count += 1;
      }
      return count;
    });
    // Two copies of one batch racing: the loser hits a unique key and rolls
    // back. Run it once more; it then skips what the winner stored.
    const accepted = await store().catch((err) => {
      if (isUniqueViolation(err)) return store();
      throw err;
    });
    return c.json({ accepted }, 200);
  });

  // --- admin ----------------------------------------------------------------

  app.get("/admin/testers", admin, async (c) => {
    const testers = (
      await pool.query(
        `SELECT t.id, t.first_seen, t.last_seen, t.platform, t.user_agent_family, s.contact
         FROM testers t LEFT JOIN signups s ON s.id = t.signup_id`,
      )
    ).rows;
    const attempts = (await pool.query("SELECT tester_id, level, outcome, stars, time_total FROM attempts")).rows;
    const byTester = new Map();
    for (const a of attempts) {
      if (!byTester.has(a.tester_id)) byTester.set(a.tester_id, []);
      byTester.get(a.tester_id).push(a);
    }
    const rows = testers.map((t) => {
      const list = byTester.get(t.id) ?? [];
      const best = new Map();
      let furthest = 0;
      let time = 0;
      for (const a of list) {
        best.set(a.level, Math.max(best.get(a.level) ?? 0, a.stars));
        if (a.outcome === "win") furthest = Math.max(furthest, a.level);
        time += Number(a.time_total);
      }
      return {
        tester_id: t.id,
        contact: t.contact ?? null,
        platform: t.platform,
        user_agent_family: t.user_agent_family,
        first_seen: t.first_seen,
        last_seen: t.last_seen,
        furthest_level_won: furthest,
        total_stars: [...best.values()].reduce((s, v) => s + v, 0),
        attempts: list.length,
        time_total: round(time, 1),
      };
    });
    rows.sort((a, b) => new Date(b.last_seen) - new Date(a.last_seen));
    return c.json({ testers: rows });
  });

  app.get("/admin/levels", admin, async (c) => {
    const attempts = (await pool.query("SELECT tester_id, level, outcome, time_total FROM attempts")).rows;
    const levels = [];
    for (let level = 1; level <= LEVEL_COUNT; level++) {
      const list = attempts.filter((a) => a.level === level);
      const outcomes = Object.fromEntries(OUTCOMES.map((o) => [o, 0]));
      for (const a of list) outcomes[a.outcome] = (outcomes[a.outcome] ?? 0) + 1;
      const wins = outcomes.win;
      levels.push({
        level,
        attempts: list.length,
        testers: new Set(list.map((a) => a.tester_id)).size,
        wins,
        win_rate: list.length ? round(wins / list.length, 3) : null,
        outcomes,
        median_time_total: median(list.map((a) => Number(a.time_total))),
      });
    }
    return c.json({ levels });
  });

  app.get("/admin/attempts/:id", admin, async (c) => {
    const id = c.req.param("id");
    if (!uuid.safeParse(id).success) return c.json({ error: "invalid request: id must be a uuid" }, 400);
    const found = await pool.query("SELECT * FROM attempts WHERE id = $1", [id]);
    if (found.rows.length === 0) return c.json({ error: "unknown attempt" }, 404);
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

/** Creates the tester row on first sight, or touches last_seen. */
async function upsertTester(client, id, c, platform = null) {
  const family = userAgentFamily(c.req.header("user-agent") ?? "");
  await client.query(
    "INSERT INTO testers (id, platform, user_agent_family) VALUES ($1, $2, $3) ON CONFLICT (id) DO NOTHING",
    [id, platform, family],
  );
  await client.query(
    "UPDATE testers SET last_seen = now(), platform = COALESCE($2, platform), user_agent_family = COALESCE($3, user_agent_family) WHERE id = $1",
    [id, platform, family],
  );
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

function median(values) {
  if (values.length === 0) return null;
  const s = [...values].sort((a, b) => a - b);
  const mid = Math.floor(s.length / 2);
  return round(s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2, 1);
}

function round(n, digits) {
  const f = 10 ** digits;
  return Math.round(n * f) / f;
}
