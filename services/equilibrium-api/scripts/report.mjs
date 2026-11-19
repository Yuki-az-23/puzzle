#!/usr/bin/env node
// Prints the admin analytics as plain-text tables.
//
//   API_URL=https://<service>.up.railway.app ADMIN_TOKEN=... node scripts/report.mjs
//   node scripts/report.mjs levels          only the per-level funnel
//   node scripts/report.mjs counts [build] [from] [to]   anonymous level counts
//                                 (dates YYYY-MM-DD; a first argument that is a date is `from`)
//   node scripts/report.mjs testers         only the per-tester progress
//   node scripts/report.mjs attempts <tester id>   one tester's attempts and their ids
//   node scripts/report.mjs attempt <id>    one attempt with its turns (attempt id or client_id)
//
// API_URL is the Railway service's own public domain. The admin routes do not
// exist through the public site: a request that arrives through the Worker gets
// 404. ADMIN_TOKEN is the service's ADMIN_TOKEN variable. The service allows
// 10 admin calls a minute; one run of this script makes at most 2.

const API_URL = (process.env.API_URL ?? "").replace(/\/+$/, "");
const ADMIN_TOKEN = process.env.ADMIN_TOKEN ?? "";

if (!API_URL || !ADMIN_TOKEN) {
  console.error("Set API_URL (the Railway service domain) and ADMIN_TOKEN, for example:");
  console.error("  API_URL=https://equilibrium-api-production.up.railway.app ADMIN_TOKEN=... node scripts/report.mjs");
  process.exit(2);
}

async function get(path) {
  const res = await fetch(`${API_URL}${path}`, { headers: { authorization: `Bearer ${ADMIN_TOKEN}` } });
  if (!res.ok) {
    console.error(`${path}: HTTP ${res.status} ${await res.text()}`);
    process.exit(1);
  }
  return res.json();
}

/** Renders rows (objects) as an aligned text table with the given columns. */
function table(rows, columns) {
  const cell = (v) => (v === null || v === undefined ? "-" : typeof v === "object" ? JSON.stringify(v) : String(v));
  const widths = columns.map(([key, title]) => Math.max(title.length, ...rows.map((r) => cell(r[key]).length)));
  const line = (vals) => vals.map((v, i) => v.padEnd(widths[i])).join("  ").trimEnd();
  const out = [line(columns.map(([, title]) => title)), line(widths.map((w) => "-".repeat(w)))];
  for (const r of rows) out.push(line(columns.map(([key]) => cell(r[key]))));
  return out.join("\n");
}

async function levels() {
  const { levels } = await get("/admin/levels");
  const rows = levels.map((l) => ({
    ...l,
    win_rate: l.win_rate === null ? null : `${Math.round(l.win_rate * 100)}%`,
    overload: l.outcomes.overload,
    stasis: l.outcomes.stasis,
    incomplete: l.outcomes.incomplete,
  }));
  console.log("\nLEVELS");
  console.log(
    table(rows, [
      ["level", "Level"],
      ["testers", "Testers"],
      ["attempts", "Attempts"],
      ["wins", "Wins"],
      ["win_rate", "Win rate"],
      ["overload", "Overload"],
      ["stasis", "Stasis"],
      ["incomplete", "Incomplete"],
      ["median_time_total", "Median s"],
    ]),
  );
}

async function counts(build, from, to) {
  const query = new URLSearchParams(Object.entries({ build, from, to }).filter(([, v]) => v));
  const { levels } = await get(`/admin/counts${query.size ? `?${query}` : ""}`);
  const rows = levels.map((l) => ({
    ...l,
    win_rate: l.tries ? `${Math.round((l.wins / l.tries) * 100)}%` : null,
    overload: l.outcomes.overload,
    stasis: l.outcomes.stasis,
    incomplete: l.outcomes.incomplete,
    star_counts: l.stars.join("/"),
  }));
  console.log("\nCOUNTS (anonymous, every player)");
  console.log(
    table(rows, [
      ["level", "Level"],
      ["tries", "Tries"],
      ["wins", "Wins"],
      ["first_wins", "First wins"],
      ["win_rate", "Win rate"],
      ["overload", "Overload"],
      ["stasis", "Stasis"],
      ["incomplete", "Incomplete"],
      ["star_counts", "Stars 0/1/2/3"],
    ]),
  );
}

async function testers() {
  const { testers } = await get("/admin/testers");
  console.log(`\nTESTERS (${testers.length})`);
  console.log(
    table(
      testers.map((t) => ({ ...t, last_seen: String(t.last_seen).slice(0, 16).replace("T", " ") })),
      [
        ["tester_id", "Tester"],
        ["contact", "Contact"],
        ["furthest_level_won", "Furthest won"],
        ["total_stars", "Stars"],
        ["attempts", "Attempts"],
        ["time_total", "Time s"],
        ["user_agent_family", "Browser"],
        ["last_seen", "Last seen (UTC)"],
      ],
    ),
  );
}

async function attempts(tester) {
  const { attempts: rows } = await get(`/admin/testers/${encodeURIComponent(tester)}/attempts`);
  console.log(`\nATTEMPTS OF ${tester} (${rows.length}, newest first)`);
  console.log(
    table(
      rows.map((a) => ({ ...a, finished_at: String(a.finished_at).slice(0, 16).replace("T", " ") })),
      [
        ["id", "Attempt id"],
        ["level", "Level"],
        ["attempt_no", "Try"],
        ["outcome", "Outcome"],
        ["stars", "Stars"],
        ["score", "Score"],
        ["detail", "Detail"],
        ["finished_at", "Finished (UTC)"],
      ],
    ),
  );
}

async function attempt(id) {
  const { attempt: a, turns } = await get(`/admin/attempts/${encodeURIComponent(id)}`);
  console.log(`\nATTEMPT ${a.id}`);
  console.log(
    table(
      Object.entries(a).map(([field, value]) => ({ field, value })),
      [
        ["field", "Field"],
        ["value", "Value"],
      ],
    ),
  );
  console.log(`\nTURNS (${turns.length})`);
  console.log(
    table(
      turns.map((t) => ({
        ...t,
        layout: t.layout.map((p) => `${p.type}@${p.cell.join(",")}${p.dir === undefined ? "" : `>${p.dir}`}`).join(" "),
        losses: t.losses.map((l) => `${l.reason}x${l.count}`).join(" "),
      })),
      [
        ["wave", "Wave"],
        ["collected", "Collected"],
        ["lost", "Lost"],
        ["chaos_after", "Chaos after"],
        ["layout", "Layout"],
        ["losses", "Losses"],
      ],
    ),
  );
}

const [what, arg, from, to] = process.argv.slice(2);
if (what === "levels") await levels();
else if (what === "counts") {
  // A first argument that looks like a date is `from`, not a build.
  if (arg && /^\d{4}-\d{2}-\d{2}$/.test(arg)) await counts(undefined, arg, from);
  else await counts(arg, from, to);
}
else if (what === "testers") await testers();
else if (what === "attempts" && arg) await attempts(arg);
else if (what === "attempt" && arg) await attempt(arg);
else if (!what) {
  await levels();
  await testers();
} else {
  console.error("usage: node scripts/report.mjs [levels | counts [build|from] [from] [to] | testers | attempts <tester id> | attempt <id>]");
  process.exit(2);
}
