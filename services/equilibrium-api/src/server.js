// Entry point (npm start): reads the environment, migrates the database, serves.
//
// Env: DATABASE_URL (required), EDGE_SECRET, ADMIN_TOKEN, PORT (default 8080),
// RETENTION_START (optional; see below).
// EDGE_SECRET and ADMIN_TOKEN must each be at least 32 characters
// (MIN_SECRET_LENGTH). A missing or shorter EDGE_SECRET refuses every write; a
// missing or shorter ADMIN_TOKEN turns the admin routes off. Both are logged,
// not fatal, so /health still passes while the service is being set up.
//
// Retention (src/retention.js) runs in this process: once after the
// migrations, then every 24 hours. It is off until RETENTION_START is a day
// (YYYY-MM-DD): without it nothing is summed and nothing is deleted. A run that
// fails is logged and tried again the next day; it never stops the server.

import { serve } from "@hono/node-server";
import { createApp } from "./app.js";
import { createPool, migrate } from "./db.js";
import { retentionStart, runRetention } from "./retention.js";
import { MIN_SECRET_LENGTH, usableSecret } from "./security.js";

const { DATABASE_URL, EDGE_SECRET = "", ADMIN_TOKEN = "", PORT = "8080" } = process.env;

if (!DATABASE_URL) {
  console.error("DATABASE_URL is not set");
  process.exit(1);
}
const edgeSecret = usableSecret(EDGE_SECRET);
const adminToken = usableSecret(ADMIN_TOKEN);
if (!edgeSecret) {
  console.error(`EDGE_SECRET is missing or shorter than ${MIN_SECRET_LENGTH} characters: every write will be refused`);
}
if (!adminToken) {
  console.error(`ADMIN_TOKEN is missing or shorter than ${MIN_SECRET_LENGTH} characters: the admin routes are off`);
}

const pool = createPool(DATABASE_URL);
const ran = await migrate(pool);
console.log(ran.length ? `migrations applied: ${ran.join(", ")}` : "database schema up to date");

const DAY_MS = 24 * 60 * 60 * 1000;
const start = retentionStart();
if (start === null) {
  console.log(
    process.env.RETENTION_START
      ? "retention is off: RETENTION_START is not a day written YYYY-MM-DD"
      : "retention is off: RETENTION_START is not set",
  );
} else {
  let running = false;
  const retain = async () => {
    if (running) return;
    running = true;
    try {
      const done = await runRetention(pool, new Date(), start);
      console.log(
        `retention: summed ${done.months_summed.join(", ") || "no month"}, ${done.unsummed} attempts in no total, ` +
          `deleted ${done.attempts_deleted} attempts and ${done.testers_deleted} testers`,
      );
    } catch (err) {
      console.error("retention failed", err);
    } finally {
      running = false;
    }
  };
  console.log(`retention is on from ${start.toISOString().slice(0, 10)}`);
  retain();
  setInterval(retain, DAY_MS).unref();
}

const app = createApp({ pool, edgeSecret, adminToken });
const server = serve({ fetch: app.fetch, port: Number(PORT), hostname: "::" }, (info) => {
  console.log(`equilibrium-api listening on port ${info.port}`);
});

function shutdown() {
  server.close(() => pool.end().then(() => process.exit(0)));
  setTimeout(() => process.exit(0), 5000).unref();
}
process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);
