// Retention (spec 15.28, sections 4.3 and 4.6): play data under a tester id
// lives three months. Before it goes, the part of it that players agreed to
// publish is added to anonymous totals.
//
//   RETENTION_MONTHS, MIN_GROUP   3 and 5
//   TOTALS_COLUMNS                [[name, description], ...] of a published row
//   cutoff(now)                   now minus three calendar months, UTC
//   retentionStart(env)           the switch: the Date of RETENTION_START, or null
//   runRetention(pool, now, start)  sums, then deletes; see below
//   deleteExpired(pool, now)      the deletion step alone
//   totalsRows(pool)              the published rows, flat, in TOTALS_COLUMNS order
//
// The switch. Without RETENTION_START (a day, YYYY-MM-DD, read as UTC
// midnight) runRetention() does nothing at all: no row is summed and none is
// deleted. The owner sets it on the day the texts that name the three months
// and the publication go live.
//
// runRetention(), with a start date:
//   1. Totals first. Every UTC calendar month of attempts.created_at that has
//      attempts, is not in totals_months and whose first day is at or before
//      cutoff(now) is summed, once, in one transaction, while all of its rows
//      still exist. Only its summable attempts are counted: those that have an
//      attempt_actions row (so: sent at Detailed under the text that names the
//      publication) and were created on or after the start date. A "Results
//      only" attempt, a Detailed attempt under the earlier text and every row
//      from before the start date are in no total. The month is recorded in
//      totals_months also when nothing in it was summable.
//   2. Then deletion, in one transaction: the attempt_actions, attempt_turns
//      and attempts rows (in that order) of every attempt with created_at
//      before cutoff(now) whose month is in totals_months, summable or not;
//      then every testers row with no attempts and last_seen before the
//      cutoff (a sign-up that named it keeps its row and loses the link).
//
// So a month is summed on the day its first day turns three months old, and
// its attempts are deleted day by day after that: an attempt from the end of a
// month is in the totals when it is about two months old. From then on a
// player's delete cannot take it out, because nothing in a total says whose
// it was.
//
// A row of the totals is keyed by month, level, build, language, input kind
// and screen form (`lang` and `form` from the attempt's context, `via` from
// viaOf(); "unknown" where the attempt does not say). Folding: while a key has
// fewer than MIN_GROUP distinct testers among the month's summable attempts,
// its attempts move to a wider key: first `lang` becomes "other", then `via`,
// then `form`, recounting after each step. Attempts whose key is still under
// MIN_GROUP after all three are added to no row and counted in `unsummed`.
// The tester ids are used for this count only; no stored row has one.
//
// `build` is the one key the client writes as free text (up to 40 characters,
// see schemas.js), and the totals are public, so it is published only when it
// is a version number (publicBuild(): 2 to 4 groups of 1 to 3 digits joined by
// dots, as application/config/version in project.godot). Any other build
// counts under "other" before the folding starts, so no text a sender made up
// reaches the public files. The stored attempt keeps what was sent.
//
// pulses_to_first_win is a within-month sum: for each summable attempt of the
// month that is a first win, the pulses of the summable attempts of the same
// tester, build and level in that month, up to and including it (in the order
// created_at, attempt_no, finished_at; a batch is stored with one created_at),
// added to the row the winning attempt is counted in. Pulses of an earlier
// month are not in it, so it can be lower than the three-month value of
// measureRows(). The build is part of the key because a level number means
// the board of the build that played it (0.42.0 renumbered the levels: old
// 2-55 are 11-64), so pulses of one build never add to another's first win.
//
// Months and the cutoff are worked out here, not in SQL (pg-mem, the test
// database, has no AT TIME ZONE), and every query takes plain time ranges.

import { transaction } from "./db.js";
import { addCounters, countersOf, viaOf } from "./measures.js";
import { EVENT_KINDS, ONS, WHYS } from "./schemas.js";

export const RETENTION_MONTHS = 3;
/** The fewest testers a published row may be about. */
export const MIN_GROUP = 5;

const UNKNOWN = "unknown";
const OTHER = "other";
/** A build that may be published: a version number, nothing else. */
const PUBLIC_BUILD = /^\d{1,3}(\.\d{1,3}){1,3}$/;
/** How many attempts' events are read at a time while a month is summed. */
const READ_CHUNK = 200;

const EVENT_NOTES = {
  plan: "planning of a wave began",
  select: "an operator was armed",
  pick: "a placed operator was selected",
  clear: "the armed operator or the selection was dropped",
  place: "an operator was placed",
  move: "a placed operator was moved",
  rotate: "a placed operator was turned",
  remove: "a placed operator was removed",
  refuse: "an edit was refused",
  press: "a press or hold on a cell that starts no action",
  pulse: "a pulse started",
  skip: "the player skipped the replay",
  hint: "a hint was shown",
  hint_close: "a hint went away",
  rewind: "a rewind happened",
  rewind_refuse: "a rewind was refused",
  restart: "the level was restarted",
  tut_open: "the tutorial opened",
  tut_step: "a tutorial step was shown",
  tut_close: "the tutorial closed",
  marks: "the mistake markers were switched",
  lang: "the language changed during the level",
  flip: "the screen form changed",
  leave: "the player left for Settings or the menu",
};

const COUNTER_NOTES = {
  attempts: "attempts in this row; a level left for the menu is an attempt too",
  wins: "attempts that were won",
  first_wins: "attempts that were the tester's first win of the level",
  waves_played: "waves played in the run that ended the attempt (after its last restart)",
  pulses: "pulse events, counting waves undone by a rewind and tries before a restart",
  skips: "skip events: the player skipped a replay",
  first_place_sum: "seconds from the start of planning a wave to its first placed operator, added up over the plannings that have one; divide by first_place_n",
  first_place_n: "plannings of a wave that have a first placed operator",
  hints_idle: "hints with no place, move, rotate or remove before the next pulse",
  hints_idle_closed: "those of hints_idle that the player closed before that pulse",
  place_remove: "operators removed in the same planning of a wave in which they were placed or moved to that cell",
};

/** The columns of a published row, in order: [name, description]. */
export const TOTALS_COLUMNS = (() => {
  const columns = [
    ["month", "the UTC calendar month the attempts were stored in, YYYY-MM"],
    ["level", "the level, 1 to 64, numbered as the row's build numbers them (from build 0.42.0 a level n of 2 or more of builds 0.41.x is level n + 9; earlier builds had 48 or 25 levels)"],
    ["build", `the game build that sent the attempts, a version number such as 0.26.0; "${OTHER}" for attempts whose build was not a version number`],
    ["lang", `the game's language when the attempt ended; "${UNKNOWN}" when not sent, "${OTHER}" for languages folded together because fewer than ${MIN_GROUP} testers shared one`],
    ["via", `the input kind most of the attempt's actions used: touch, mouse or key (keyboard and gamepad); "${UNKNOWN}" or "${OTHER}" as for lang`],
    ["form", `the screen form when the attempt ended: portrait or landscape; "${UNKNOWN}" or "${OTHER}" as for lang`],
  ];
  // The shape of one attempt's counters gives the rest, so a counter added to
  // countersOf() is published under its own name.
  for (const [name, value] of Object.entries(countersOf({ events: [] }))) {
    if (name === "ev") {
      for (const k of EVENT_KINDS) columns.push([`ev_${k}`, `"${k}" events: ${EVENT_NOTES[k] ?? "an event of that kind"}`]);
    } else if (name === "refuse_why") {
      for (const why of WHYS) columns.push([`refuse_${why}`, `refused edits with the reason "${why}"`]);
    } else if (name === "on") {
      for (const on of ONS) columns.push([`on_${on}`, `presses and refused edits together, where the cell held: ${on}`]);
    } else if (typeof value === "number") {
      columns.push([name, COUNTER_NOTES[name] ?? `the attempts' "${name}" counters, added up`]);
    }
  }
  columns.push([
    "pulses_to_first_win",
    "for each first win in this row: pulses by the same tester on that level of the same build in the same month, up to and including the first win; earlier months are not included. Divide by first_wins for an average.",
  ]);
  return columns;
})();

/** `now` minus three calendar months, UTC. A day the earlier month lacks is its last day. */
export function cutoff(now) {
  const at = new Date(now);
  const day = at.getUTCDate();
  at.setUTCDate(1);
  at.setUTCMonth(at.getUTCMonth() - RETENTION_MONTHS);
  const last = new Date(Date.UTC(at.getUTCFullYear(), at.getUTCMonth() + 1, 0)).getUTCDate();
  at.setUTCDate(Math.min(day, last));
  return at;
}

/**
 * The day retention starts: RETENTION_START (YYYY-MM-DD) as UTC midnight, or
 * null when it is missing or is not a real calendar day written that way.
 */
export function retentionStart(env = process.env) {
  const value = String(env.RETENTION_START ?? "").trim();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
  const at = new Date(`${value}T00:00:00Z`);
  if (Number.isNaN(at.getTime()) || at.toISOString().slice(0, 10) !== value) return null;
  return at;
}

const monthOf = (date) => new Date(date).toISOString().slice(0, 7);
const monthStart = (month) => new Date(`${month}-01T00:00:00Z`);
function nextMonth(month) {
  const at = monthStart(month);
  at.setUTCMonth(at.getUTCMonth() + 1);
  return monthOf(at);
}

/** The months from the one of `from` to the one of `to`, both included. */
function monthsBetween(from, to) {
  const months = [];
  for (let month = monthOf(from); month <= monthOf(to); month = nextMonth(month)) months.push(month);
  return months;
}

/** A jsonb value as node-postgres gives it (parsed), or as text. */
function json(value) {
  if (typeof value !== "string") return value ?? null;
  try {
    return JSON.parse(value);
  } catch {
    return null;
  }
}

const word = (value) => (typeof value === "string" && value !== "" ? value : UNKNOWN);
const time = (value) => new Date(value).getTime() || 0;
const marks = (from, n) => Array.from({ length: n }, (_, i) => `$${from + i}`).join(", ");

/**
 * Sums, then deletes. `start` null: nothing is touched. Returns
 * {months_summed, unsummed, attempts_deleted, testers_deleted}; `unsummed` is
 * the summable attempts that were added to no row because their key stayed
 * under MIN_GROUP testers.
 */
export async function runRetention(pool, now = new Date(), start = retentionStart()) {
  const out = { months_summed: [], unsummed: 0, attempts_deleted: 0, testers_deleted: 0 };
  if (!(start instanceof Date) || Number.isNaN(start.getTime())) return out;
  const limit = cutoff(now);

  const oldest = (await pool.query("SELECT min(created_at) AS oldest FROM attempts")).rows[0]?.oldest;
  if (oldest) {
    const done = new Set((await pool.query("SELECT month FROM totals_months")).rows.map((r) => r.month));
    for (const month of monthsBetween(oldest, limit)) {
      // monthsBetween() ends at the cutoff's own month, whose first day is at or before it.
      if (done.has(month)) continue;
      const unsummed = await sumMonth(pool, month, start);
      if (unsummed === null) continue; // a month with no attempts
      out.months_summed.push(month);
      out.unsummed += unsummed;
    }
  }

  Object.assign(out, await deleteExpired(pool, now));
  return out;
}

/**
 * The build as the totals may show it: the version number itself, or "other"
 * for anything else (the client sends it as free text).
 */
export function publicBuild(build) {
  return typeof build === "string" && PUBLIC_BUILD.test(build) ? build : OTHER;
}

/**
 * Sums one month into public_totals and records it in totals_months, in one
 * transaction. Returns how many summable attempts were added to no row, or
 * null when the month has no attempts at all (nothing is recorded then).
 */
async function sumMonth(pool, month, start) {
  const from = monthStart(month);
  const to = monthStart(nextMonth(month));
  return transaction(pool, async (client) => {
    const any = await client.query("SELECT id FROM attempts WHERE created_at >= $1 AND created_at < $2 LIMIT 1", [from, to]);
    if (any.rows.length === 0) return null;
    // First, so a second process summing the same month waits here and then
    // fails on the key, instead of adding the month twice.
    await client.query("INSERT INTO totals_months (month) VALUES ($1)", [month]);

    const attempts = (
      await client.query(
        `SELECT id, tester_id, level, attempt_no, outcome, turns_played, first_win, finished_at, created_at, build
         FROM attempts
         WHERE created_at >= $1 AND created_at < $2 AND id IN (SELECT attempt_id FROM attempt_actions)`,
        [from > start ? from : start, to],
      )
    ).rows;

    // One small item per attempt; the events are read in chunks and let go.
    const items = [];
    for (let at = 0; at < attempts.length; at += READ_CHUNK) {
      const chunk = attempts.slice(at, at + READ_CHUNK);
      const stored = new Map();
      const found = await client.query(
        `SELECT attempt_id, events, context FROM attempt_actions WHERE attempt_id IN (${marks(1, chunk.length)})`,
        chunk.map((a) => a.id),
      );
      for (const r of found.rows) stored.set(String(r.attempt_id), r);
      for (const a of chunk) {
        const row = stored.get(String(a.id));
        if (!row) continue;
        const events = json(row.events);
        const context = json(row.context) ?? {};
        items.push({
          a,
          tester: String(a.tester_id),
          // level, build, then the three that fold: lang, via, form.
          names: [Number(a.level), publicBuild(a.build), word(context.lang), viaOf(events), word(context.form)],
          n: countersOf({ outcome: a.outcome, turns_played: a.turns_played, first_win: a.first_win, events }),
        });
      }
    }

    const keyOf = (item) => JSON.stringify(item.names);
    const small = () => {
      const testers = new Map();
      for (const item of items) {
        if (!testers.has(keyOf(item))) testers.set(keyOf(item), new Set());
        testers.get(keyOf(item)).add(item.tester);
      }
      return items.filter((item) => testers.get(keyOf(item)).size < MIN_GROUP);
    };
    for (const index of [2, 3, 4]) {
      for (const item of small()) item.names[index] = OTHER;
    }
    const left = new Set(small());

    const rows = new Map();
    for (const item of items) {
      if (left.has(item)) continue;
      if (!rows.has(keyOf(item))) rows.set(keyOf(item), { names: item.names, n: {}, toFirstWin: 0 });
      item.row = rows.get(keyOf(item));
      addCounters(item.row.n, item.n);
    }

    // Measure 6, within the month: every attempt counts towards it, also one
    // that is in no row; the sum goes to the row of the winning attempt.
    const perTesterLevel = new Map();
    for (const item of items) {
      const pair = `${item.tester} ${item.a.build} ${item.a.level}`;
      if (!perTesterLevel.has(pair)) perTesterLevel.set(pair, []);
      perTesterLevel.get(pair).push(item);
    }
    for (const list of perTesterLevel.values()) {
      list.sort(
        (x, y) =>
          time(x.a.created_at) - time(y.a.created_at) ||
          x.a.attempt_no - y.a.attempt_no ||
          time(x.a.finished_at) - time(y.a.finished_at),
      );
      let pulses = 0;
      for (const item of list) {
        pulses += item.n.pulses;
        if (item.n.first_wins === 1 && item.row) item.row.toFirstWin += pulses;
      }
    }

    for (const { names, n, toFirstWin } of rows.values()) {
      await client.query(
        "INSERT INTO public_totals (month, level, build, lang, via, form, n) VALUES ($1, $2, $3, $4, $5, $6, $7)",
        [month, ...names, JSON.stringify({ ...n, pulses_to_first_win: toFirstWin })],
      );
    }
    return left.size;
  });
}

/**
 * The deletion step, in one transaction: attempts created before cutoff(now)
 * whose month is in totals_months, with their turns and action rows; then the
 * testers left with no attempts and not seen since the cutoff. An old attempt
 * whose month was not summed is never deleted. Returns {attempts_deleted,
 * testers_deleted}.
 */
export async function deleteExpired(pool, now = new Date()) {
  const limit = cutoff(now);
  return transaction(pool, async (client) => {
    let attemptsDeleted = 0;
    const oldest = (await client.query("SELECT min(created_at) AS oldest FROM attempts WHERE created_at < $1", [limit])).rows[0]?.oldest;
    if (oldest) {
      const summed = new Set((await client.query("SELECT month FROM totals_months")).rows.map((r) => r.month));
      for (const month of monthsBetween(oldest, limit)) {
        if (!summed.has(month)) continue;
        const next = monthStart(nextMonth(month));
        const range = [monthStart(month), next < limit ? next : limit];
        const own = "(SELECT id FROM attempts WHERE created_at >= $1 AND created_at < $2)";
        await client.query(`DELETE FROM attempt_actions WHERE attempt_id IN ${own}`, range);
        await client.query(`DELETE FROM attempt_turns WHERE attempt_id IN ${own}`, range);
        const gone = await client.query("DELETE FROM attempts WHERE created_at >= $1 AND created_at < $2 RETURNING id", range);
        attemptsDeleted += gone.rows.length;
      }
    }

    // The condition is in the DELETE itself: a tester that a batch touches
    // while this runs has a new last_seen when the row lock is free, and stays.
    const gone = await client.query(
      `DELETE FROM testers
       WHERE last_seen < $1 AND id NOT IN (SELECT tester_id FROM attempts)
       RETURNING id`,
      [limit],
    );
    const ids = gone.rows.map((r) => r.id);
    if (ids.length > 0) {
      await client.query(`UPDATE signups SET tester_id = NULL WHERE tester_id IN (${marks(1, ids.length)})`, ids);
    }
    return { attempts_deleted: attemptsDeleted, testers_deleted: ids.length };
  });
}

/** One published row: the key, then every counter by its column name. */
function flatten(row) {
  const n = json(row.n) ?? {};
  const flat = { month: row.month, level: Number(row.level), build: row.build, lang: row.lang, via: row.via, form: row.form };
  const groups = [["ev_", n.ev], ["refuse_", n.refuse_why], ["on_", n.on]];
  for (const [name] of TOTALS_COLUMNS.slice(6)) {
    const group = groups.find(([prefix]) => name.startsWith(prefix));
    const value = group ? group[1]?.[name.slice(group[0].length)] : n[name];
    flat[name] = Number.isFinite(value) ? value : 0;
  }
  return flat;
}

/** The public_totals rows as flat objects in TOTALS_COLUMNS order, sorted by their key. */
export async function totalsRows(pool) {
  const { rows } = await pool.query("SELECT month, level, build, lang, via, form, n FROM public_totals");
  const flat = rows.map(flatten);
  const order = ["month", "level", "build", "lang", "via", "form"];
  flat.sort((x, y) => {
    for (const name of order) {
      if (x[name] !== y[name]) return x[name] < y[name] ? -1 : 1;
    }
    return 0;
  });
  return flat;
}
