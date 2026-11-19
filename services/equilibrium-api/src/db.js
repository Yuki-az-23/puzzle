// Database access: the pool factory and the migration runner.
//
// migrate(pool) runs every migrations/*.sql file in name order that is not yet
// listed in schema_migrations, each inside a transaction, and records it. The
// files are idempotent on their own as well, so a crash between running a file
// and recording it does no harm on the next boot.

import { readdir, readFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import path from "node:path";
import pg from "pg";

const MIGRATIONS_DIR = fileURLToPath(new URL("../migrations/", import.meta.url));

/**
 * A pg Pool for DATABASE_URL. Railway's private network URL needs no TLS; a URL
 * with ?sslmode=... is handled by pg itself.
 */
export function createPool(databaseUrl) {
  return new pg.Pool({ connectionString: databaseUrl, max: 10 });
}

/** Applies pending migrations. Returns the names of the files it ran. */
export async function migrate(pool, dir = MIGRATIONS_DIR) {
  // Looked up first rather than relying on IF NOT EXISTS alone: pg-mem (the
  // test database) refuses CREATE TABLE IF NOT EXISTS on an existing table.
  const known = await pool.query(
    "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'schema_migrations'",
  );
  if (known.rows.length === 0) {
    await pool.query(
      "CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())",
    );
  }
  const done = new Set((await pool.query("SELECT name FROM schema_migrations")).rows.map((r) => r.name));
  const files = (await readdir(dir)).filter((f) => f.endsWith(".sql")).sort();
  const ran = [];
  for (const file of files) {
    if (done.has(file)) continue;
    const sql = await readFile(path.join(dir, file), "utf8");
    await transaction(pool, async (client) => {
      await client.query(sql);
      await client.query("INSERT INTO schema_migrations (name) VALUES ($1)", [file]);
    });
    ran.push(file);
  }
  return ran;
}

/** Runs fn(client) inside BEGIN / COMMIT, rolling back on any error. */
export async function transaction(pool, fn) {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (err) {
    try {
      await client.query("ROLLBACK");
    } catch {
      // the original error matters more
    }
    throw err;
  } finally {
    client.release();
  }
}
