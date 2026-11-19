// The test database. By default an in-memory Postgres (pg-mem). With
// TEST_DATABASE_URL set, a real Postgres instead: every test then runs in a
// fresh schema of that database, so the same suite checks real SQL behaviour.
//
//   TEST_DATABASE_URL=postgres://localhost:55432/postgres npx vitest run

import { randomBytes } from "node:crypto";
import pg from "pg";
import { newDb } from "pg-mem";
import { LEVEL_MEDIAN_SQL } from "../src/app.js";
import { migrate } from "../src/db.js";

export const REAL_POSTGRES = Boolean(process.env.TEST_DATABASE_URL);

const opened = [];

/** A migrated, empty database pool. */
export async function freshPool() {
  if (REAL_POSTGRES) {
    const schema = `t_${randomBytes(6).toString("hex")}`;
    const admin = new pg.Pool({ connectionString: process.env.TEST_DATABASE_URL, max: 1 });
    await admin.query(`CREATE SCHEMA ${schema}`);
    await admin.end();
    const pool = new pg.Pool({ connectionString: process.env.TEST_DATABASE_URL, max: 10, options: `-c search_path=${schema}` });
    // migrate() looks for schema_migrations in "public"; in a test schema it is
    // simply created again, which is what a fresh database does too.
    await migrate(pool);
    opened.push({ pool, schema });
    return pool;
  }
  const db = newDb();
  // pg-mem has no ordered-set aggregates: answer the median query in JS.
  db.public.interceptQueries((sql) => {
    if (sql.trim() !== LEVEL_MEDIAN_SQL) return null;
    const byLevel = new Map();
    for (const r of db.public.many("SELECT level, time_total FROM attempts")) {
      if (!byLevel.has(r.level)) byLevel.set(r.level, []);
      byLevel.get(r.level).push(Number(r.time_total));
    }
    return [...byLevel].map(([level, times]) => {
      const s = times.sort((a, b) => a - b);
      const mid = Math.floor(s.length / 2);
      return { level, median: s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2 };
    });
  });
  const { Pool } = db.adapters.createPg();
  const pool = new Pool();
  await migrate(pool);
  return pool;
}

/** Drops the schemas a real-Postgres run made. */
export async function closeAll() {
  for (const { pool, schema } of opened.splice(0)) {
    await pool.query(`DROP SCHEMA ${schema} CASCADE`).catch(() => {});
    await pool.end().catch(() => {});
  }
}
