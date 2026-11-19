// Entry point (npm start): reads the environment, migrates the database, serves.
//
// Env: DATABASE_URL (required), EDGE_SECRET, ADMIN_TOKEN, PORT (default 8080).
// EDGE_SECRET and ADMIN_TOKEN must each be at least 32 characters
// (MIN_SECRET_LENGTH). A missing or shorter EDGE_SECRET refuses every write; a
// missing or shorter ADMIN_TOKEN turns the admin routes off. Both are logged,
// not fatal, so /health still passes while the service is being set up.

import { serve } from "@hono/node-server";
import { createApp } from "./app.js";
import { createPool, migrate } from "./db.js";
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
