#!/usr/bin/env node
// Prints the measures of the stored action events as CSV (spec 15.28, section 6):
// one row per build, language, input kind and form. See src/measures.js for
// what each column counts, and the README ("The measures").
//
//   DATABASE_URL=postgres://... node scripts/measures.mjs > measures.csv
//
// It reads the database directly: no admin route, no HTTP. DATABASE_URL is the
// Postgres service's public connection string (its Connect tab on Railway). It
// only reads; it changes no row. A group of fewer than 5 testers gives no row.

import { createPool } from "../src/db.js";
import { MEASURE_COLUMNS, measureRows, toCsv } from "../src/measures.js";

const DATABASE_URL = process.env.DATABASE_URL ?? "";

if (!DATABASE_URL) {
  console.error("Set DATABASE_URL (the Postgres connection string), for example:");
  console.error("  DATABASE_URL=postgres://... node scripts/measures.mjs > measures.csv");
  process.exit(2);
}

const pool = createPool(DATABASE_URL);
try {
  process.stdout.write(toCsv(await measureRows(pool), MEASURE_COLUMNS));
} catch (err) {
  console.error(`measures: ${err.message}`);
  process.exitCode = 1;
} finally {
  await pool.end();
}
