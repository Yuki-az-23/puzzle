// The six measures of an attempt's path (spec 15.28, section 6).
//
// Pure, except measureRows(), which reads the database:
//   countersOf(attempt)       the counters of one attempt, from its events
//   viaOf(events)             the attempt's input kind: touch | mouse | key | unknown
//   addCounters(into, n)      sums two counter objects
//   measureRows(pool)         one row per build, language, input kind and form
//   toCsv(rows, columns)      RFC 4180 text
//
// The measures, and where each is in a counter object:
//   1. seconds from a wave's `plan` to its first `place`   first_place_sum / first_place_n
//   2. `refuse` events per wave, by `why`                  refuse_why, ev.refuse / ev.plan
//   3. a `hint` with no edit before the next `pulse`       hints_idle, hints_idle_closed
//   4. `press` and `refuse` together, by `on`              on
//   5. `skip` events per attempt                           skips, attempts
//   6. pulses up to and including the first win            pulses, first_wins
// and `place_remove`: an operator placed and removed again within one wave,
// whatever the remove's `how` (button, key, secondary, hold or cycle, the tap
// that clears a piece after "up").
//
// A wave of measure 2 is a `plan` event: one planning of a wave, the time in
// which a refusal can happen. The log keeps the tries before a restart, the
// waves undone by a rewind and a wave the player left before its pulse (spec
// 4.1), and each of those has its own `plan`. `waves_played` (the summary's
// turns_played) counts the run after the last restart only, so it is never the
// divisor of a count taken over the whole log.
//
// The events were checked by src/schemas.js when they were stored. They are
// still read defensively here: an event this file does not know is not counted
// and never makes a count fail.
//
// A row of measureRows() holds no tester id and no attempt id, and a group of
// fewer than `minTesters` testers gives no row at all (it is not merged into
// another one).

import { EVENT_KINDS, ONS, VIAS, WHYS } from "./schemas.js";

/** The events that change the board. */
export const EDITS = ["place", "move", "rotate", "remove"];

/** What a row says where the attempt did not: no context, or no event with a `via`. */
const UNKNOWN = "unknown";

/** The columns of a measureRows() row, in order. */
export const MEASURE_COLUMNS = [
  "build", "lang", "via", "form", "testers", "attempts",
  "first_place_avg",
  "refuses_per_wave", ...WHYS.map((why) => `refuse_${why}`),
  "hints_idle", "hints_idle_closed",
  ...ONS.map((on) => `on_${on}`),
  "skips_per_attempt",
  "pulses_to_first_win_avg",
  "place_remove",
];

const zeros = (names) => Object.fromEntries(names.map((name) => [name, 0]));
const cellKey = (cell) => (Array.isArray(cell) ? cell.join(",") : null);
const seconds = (t) => (typeof t === "number" && Number.isFinite(t) ? t : null);

/**
 * The counters of one attempt. `attempt` is {outcome, turns_played, first_win,
 * events}; `events` may be missing (an attempt that sent only its context).
 */
export function countersOf(attempt) {
  const events = Array.isArray(attempt.events) ? attempt.events : [];
  const won = attempt.outcome === "win";
  const n = {
    attempts: 1,
    wins: won ? 1 : 0,
    first_wins: won && attempt.first_win === true ? 1 : 0,
    waves_played: Number.isInteger(attempt.turns_played) ? attempt.turns_played : 0,
    pulses: 0,
    skips: 0,
    ev: zeros(EVENT_KINDS),
    refuse_why: zeros(WHYS),
    on: zeros(ONS),
    first_place_sum: 0,
    first_place_n: 0,
    hints_idle: 0,
    hints_idle_closed: 0,
    place_remove: 0,
  };

  // Measure 1: the time of the plan that still waits for its first place.
  let planAt = null;
  // Measure 3: the hints since the last edit or pulse; true = closed by the player.
  let hints = [];
  const endHints = () => {
    n.hints_idle += hints.length;
    n.hints_idle_closed += hints.filter(Boolean).length;
    hints = [];
  };
  // The cells that got an operator since the last plan.
  const placed = new Set();

  for (const e of events) {
    if (e === null || typeof e !== "object" || !Object.hasOwn(n.ev, e.k)) continue;
    n.ev[e.k] += 1;
    if (EDITS.includes(e.k)) hints = [];
    const cell = cellKey(e.cell);
    switch (e.k) {
      case "plan":
        planAt = seconds(e.t);
        placed.clear();
        break;
      case "rewind":
      case "restart":
        planAt = null;
        break;
      case "place":
        if (planAt !== null && seconds(e.t) !== null) {
          n.first_place_sum += e.t - planAt;
          n.first_place_n += 1;
        }
        planAt = null;
        if (cell !== null) placed.add(cell);
        break;
      case "move":
        placed.delete(cellKey(e.from));
        if (cell !== null) placed.add(cell);
        break;
      case "remove":
        if (placed.delete(cell)) n.place_remove += 1;
        break;
      case "refuse":
        if (Object.hasOwn(n.refuse_why, e.why)) n.refuse_why[e.why] += 1;
        if (Object.hasOwn(n.on, e.on)) n.on[e.on] += 1;
        break;
      case "press":
        if (Object.hasOwn(n.on, e.on)) n.on[e.on] += 1;
        break;
      case "hint":
        hints.push(false);
        break;
      case "hint_close":
        if (e.by === "player") hints = hints.map(() => true);
        break;
      case "pulse":
        n.pulses += 1;
        endHints();
        break;
      case "skip":
        n.skips += 1;
        break;
    }
  }
  endHints();
  return n;
}

/**
 * The attempt's input kind: the `via` most of its events carry (a tie goes to
 * touch, then mouse, then key), "unknown" when no event carries one.
 */
export function viaOf(events) {
  const counts = zeros(VIAS);
  for (const e of Array.isArray(events) ? events : []) {
    if (e !== null && typeof e === "object" && Object.hasOwn(counts, e.via)) counts[e.via] += 1;
  }
  let best = UNKNOWN;
  let most = 0;
  for (const via of VIAS) {
    if (counts[via] > most) {
      best = via;
      most = counts[via];
    }
  }
  return best;
}

/** Adds `counters` to `into`, key by key (nested objects too). Returns `into`. */
export function addCounters(into, counters) {
  for (const [key, value] of Object.entries(counters)) {
    if (value !== null && typeof value === "object") into[key] = addCounters(into[key] ?? {}, value);
    else into[key] = (into[key] ?? 0) + value;
  }
  return into;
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
const round = (value) => Math.round(value * 100) / 100;
const ratio = (sum, n) => (n > 0 ? round(sum / n) : null);
const time = (value) => new Date(value).getTime() || 0;

/**
 * One row per (build, lang, via, form) over every attempt that has an
 * attempt_actions row, in MEASURE_COLUMNS order, sorted by those four. `lang`
 * and `form` come from the attempt's context, `via` from viaOf(); each is
 * "unknown" where the attempt does not say. A group with fewer than
 * `minTesters` distinct testers gives no row.
 *
 * refuses_per_wave (measure 2): the group's `refuse` events over its `plan`
 * events (see the header); empty when the group has no `plan` event.
 *
 * pulses_to_first_win_avg (measure 6): per tester, build and level, the
 * pulses of that tester's attempts at that level of that build (in the order
 * attempt_no, finished_at) up to and including the first with first_win
 * true, whatever group the earlier ones are in; it is counted in the group of
 * that winning attempt and averaged over the tester, build and level keys
 * that have one. The build is in the key because a level number means the
 * board of the build that played it (0.42.0 renumbered the levels).
 *
 * Two queries; the grouping is done here (pg-mem, the test database, has
 * little jsonb support). Every stored event is read once, so this is a script's
 * work, not a route's.
 */
export async function measureRows(pool, { minTesters = 5 } = {}) {
  const actions = new Map();
  for (const r of (await pool.query("SELECT attempt_id, events, context FROM attempt_actions")).rows) {
    actions.set(String(r.attempt_id), r);
  }
  const attempts = (
    await pool.query(
      `SELECT id, tester_id, level, attempt_no, outcome, turns_played, first_win, finished_at, created_at, build
       FROM attempts WHERE id IN (SELECT attempt_id FROM attempt_actions)`,
    )
  ).rows;

  const groups = new Map();
  const perTesterLevel = new Map();
  for (const a of attempts) {
    const stored = actions.get(String(a.id));
    if (!stored) continue; // stored between the two queries
    const events = json(stored.events);
    const context = json(stored.context) ?? {};
    const names = [a.build, word(context.lang), viaOf(events), word(context.form)];
    const key = JSON.stringify(names);
    if (!groups.has(key)) {
      groups.set(key, { names, testers: new Set(), n: {}, first_wins: 0, pulses_to_first_win: 0 });
    }
    const group = groups.get(key);
    const counters = countersOf({ outcome: a.outcome, turns_played: a.turns_played, first_win: a.first_win, events });
    group.testers.add(String(a.tester_id));
    addCounters(group.n, counters);

    const pair = `${a.tester_id} ${a.build} ${a.level}`;
    if (!perTesterLevel.has(pair)) perTesterLevel.set(pair, []);
    perTesterLevel.get(pair).push({ a, group, pulses: counters.pulses, won: counters.first_wins === 1 });
  }

  for (const list of perTesterLevel.values()) {
    list.sort(
      (x, y) =>
        x.a.attempt_no - y.a.attempt_no ||
        time(x.a.finished_at) - time(y.a.finished_at) ||
        time(x.a.created_at) - time(y.a.created_at),
    );
    let pulses = 0;
    for (const item of list) {
      pulses += item.pulses;
      if (!item.won) continue;
      item.group.first_wins += 1;
      item.group.pulses_to_first_win += pulses;
      break;
    }
  }

  const rows = [];
  for (const group of groups.values()) {
    if (group.testers.size < minTesters) continue;
    const [build, lang, via, form] = group.names;
    const n = group.n;
    const flat = {
      build, lang, via, form,
      testers: group.testers.size,
      attempts: n.attempts,
      first_place_avg: ratio(n.first_place_sum, n.first_place_n),
      refuses_per_wave: ratio(n.ev.refuse, n.ev.plan),
      hints_idle: n.hints_idle,
      hints_idle_closed: n.hints_idle_closed,
      skips_per_attempt: ratio(n.skips, n.attempts),
      pulses_to_first_win_avg: ratio(group.pulses_to_first_win, group.first_wins),
      place_remove: n.place_remove,
    };
    for (const why of WHYS) flat[`refuse_${why}`] = n.refuse_why[why];
    for (const on of ONS) flat[`on_${on}`] = n.on[on];
    rows.push(Object.fromEntries(MEASURE_COLUMNS.map((name) => [name, flat[name]])));
  }
  const order = ["build", "lang", "via", "form"];
  rows.sort((x, y) => {
    for (const name of order) {
      if (x[name] !== y[name]) return x[name] < y[name] ? -1 : 1;
    }
    return 0;
  });
  return rows;
}

/**
 * RFC 4180 text: the header line, then one line per row, each ended by CRLF.
 * A null or missing value is an empty field; a field with a comma, a quote or
 * a line break is quoted. A text that a spreadsheet would read as a formula
 * (it starts with = + - or @; the build is text from the client) gets a
 * leading apostrophe. Numbers are written as they are.
 */
export function toCsv(rows, columns) {
  const field = (value) => {
    if (value === null || value === undefined) return "";
    let text = String(value);
    if (typeof value === "string" && /^[=+\-@]/.test(text)) text = `'${text}`;
    return /[",\r\n]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text;
  };
  const lines = [columns.map(field).join(",")];
  for (const row of rows) lines.push(columns.map((name) => field(row[name])).join(","));
  return `${lines.join("\r\n")}\r\n`;
}
