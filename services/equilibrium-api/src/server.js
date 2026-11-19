// Entry point (npm start): reads the environment, migrates the database, serves.
//
// Env: DATABASE_URL (required), EDGE_SECRET, ADMIN_TOKEN, PORT (default 8080).
// Without EDGE_SECRET every write is refused; without ADMIN_TOKEN every admin
// call is refused. Both are logged as warnings, not errors, so /health still
// passes while the service is being set up.

import { serve } from "@hono/node-server";
import { createApp } from "./app.js";
import { createPool, migrate } from "./db.js";

const { DATABASE_URL, EDGE_SECRET = "", ADMIN_TOKEN = "", PORT = "8080" } = process.env;

if (!DATABASE_URL) {
  console.error("DATABASE_URL is not set");
  process.exit(1);
}
if (!EDGE_SECRET) console.warn("EDGE_SECRET is not set: every write will be refused");
if (!ADMIN_TOKEN) console.warn("ADMIN_TOKEN is not set: every admin call will be refused");

const pool = createPool(DATABASE_URL);
const ran = await migrate(pool);
console.log(ran.length ? `migrations applied: ${ran.join(", ")}` : "database schema up to date");

const app = createApp({ pool, edgeSecret: EDGE_SECRET, adminToken: ADMIN_TOKEN });
const server = serve({ fetch: app.fetch, port: Number(PORT), hostname: "::" }, (info) => {
  console.log(`equilibrium-api listening on port ${info.port}`);
});

function shutdown() {
  server.close(() => pool.end().then(() => process.exit(0)));
  setTimeout(() => process.exit(0), 5000).unref();
}
process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);
