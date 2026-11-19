// Request body schemas (zod). They follow the shared contract between the
// landing page, the game and this service; unknown keys are dropped, except where a schema is .strict()
// (countBody refuses them).

import { z } from "zod";

// Any 8-4-4-4-12 hex id. Postgres's uuid type accepts all of them, and the game
// makes its own ids, so the version and variant bits are not checked.
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const uuid = z.string().regex(UUID_RE, "must be a uuid");

// A level has single-digit waves; these leave room without letting one request
// turn into thousands of rows.
export const MAX_TURNS_PER_ATTEMPT = 20;
export const MAX_TURNS_PER_BATCH = 200;

const int = (min, max) => z.number().int().min(min).max(max);
const seconds = z.number().finite().min(0).max(1e7);
const chaos = z.number().finite().min(-1e6).max(1e6).nullable();
const cell = z.tuple([int(-1000, 1000), int(-1000, 1000)]);
// Postgres refuses U+0000 in text and jsonb (a 500, not a 400), and no field
// here needs control characters at all.
const NO_CONTROL = /^[^\u0000-\u001f\u007f]*$/;
const text = (min, max) => z.string().min(min).max(max).regex(NO_CONTROL, "must not contain control characters");

// ISO 8601 date-time, with or without an offset (Godot's own date strings have
// none; those are read as UTC). Postgres refuses year 0 (a 500 the game would
// resend forever) and the JS Date rolls impossible days over ("02-30" became
// "03-02"), so isRealDateTime() is required as well.
const isoDateTime = z
  .string()
  .max(40)
  .regex(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:?\d{2})?$/, "must be an ISO date-time")
  .refine(isRealDateTime, "must be a real date-time from the year 2000 to 9999");

/**
 * True when s (already matching the ISO pattern above) names a date and time
 * that exist, with the year from 2000 to 9999 both as written and in UTC.
 */
export function isRealDateTime(s) {
  const year = Number(s.slice(0, 4));
  if (year < 2000 || year > 9999) return false;
  const [hh, mm, ss] = s.slice(11, 19).split(":").map(Number);
  if (hh > 23 || mm > 59 || ss > 59) return false;
  // The calendar date as written must survive a round trip through Date.
  const day = new Date(`${s.slice(0, 10)}T00:00:00Z`);
  if (Number.isNaN(day.getTime()) || day.toISOString().slice(0, 10) !== s.slice(0, 10)) return false;
  const t = Date.parse(withZone(s));
  if (Number.isNaN(t)) return false;
  const utcYear = new Date(t).getUTCFullYear();
  return utcYear >= 2000 && utcYear <= 9999;
}

export function withZone(s) {
  return /(Z|[+-]\d{2}:?\d{2})$/.test(s) ? s : `${s}Z`;
}

export const signupBody = z.object({
  contact: z.string().trim().min(1).max(120).regex(NO_CONTROL, "must not contain control characters"),
  device: z.enum(["desktop", "phone", "both"]),
  reader: z.boolean(),
  motion: z.boolean(),
  colour: z.boolean(),
  tester_id: uuid.optional(),
});

export const tokenBody = z.object({
  token: z.string().min(16).max(200),
});

export const linkBody = z.object({
  tester_id: uuid,
  token: z.string().min(16).max(200),
});

// Operator state beyond type, cell and dir (data minimisation): flat and small,
// at most 8 keys named like identifiers, each a finite number or a boolean. No
// strings and no nesting, so no free text can reach attempt_turns.layout.
const extraFields = z
  .record(
    z.string().regex(/^[a-z][a-z0-9_]{0,23}$/, "must be a short lower-case name"),
    z.union([z.number().finite(), z.boolean()]),
  )
  .refine((o) => Object.keys(o).length <= 8, "must have at most 8 keys");

const placement = z.object({
  type: z.enum(["adder", "subtractor", "multiplier", "divider"]),
  cell,
  dir: int(-360, 360).optional(),
  extra: extraFields.optional(),
});

const loss = z.object({
  reason: text(1, 60),
  cell: cell.nullable(),
  count: int(0, 100000),
});

const turn = z.object({
  wave: int(0, 1000),
  layout: z.array(placement).max(100),
  collected: int(0, 1000000),
  lost: int(0, 1000000),
  chaos_after: chaos,
  losses: z.array(loss).max(100),
});

const attempt = z.object({
  client_id: uuid,
  level: int(1, 25),
  attempt_no: int(1, 1000000),
  outcome: z.enum(["win", "overload", "stasis", "incomplete"]),
  stars: int(0, 3),
  score: int(-2147483648, 2147483647),
  turns_played: int(0, 1000),
  turns_total: int(0, 1000),
  chaos,
  hints_used: int(0, 100000),
  rewinds_used: int(0, 100000),
  lost_total: int(0, 1000000),
  time_total: seconds,
  time_plan: seconds,
  time_replay: seconds,
  finished_at: isoDateTime,
  turns: z.array(turn).max(MAX_TURNS_PER_ATTEMPT).optional(),
});

export const attemptBatchBody = z.object({
  tester_id: uuid,
  build: text(1, 40),
  platform: z.literal("web"),
  detail: z.enum(["anonymous", "detailed"]),
  attempts: z
    .array(attempt)
    .min(1)
    .max(20)
    .refine(
      (list) => list.reduce((n, a) => n + (a.turns?.length ?? 0), 0) <= MAX_TURNS_PER_BATCH,
      `must hold at most ${MAX_TURNS_PER_BATCH} turns in all`,
    ),
});

// One finished level, counted without an identity: nothing here can say who
// played, and unknown keys (a tester_id, say) are refused, not dropped.
export const countBody = z
  .object({
    level: int(1, 25),
    outcome: z.enum(["win", "overload", "stasis", "incomplete"]),
    stars: int(0, 3),
    first_win: z.boolean(),
    build: text(1, 40),
  })
  .strict()
  .refine((b) => !b.first_win || b.outcome === "win", {
    message: "first_win may be true only when outcome is win",
    path: ["first_win"],
  });

/** A short, human-readable summary of a zod error for the {error} body. */
export function describeError(error) {
  const first = error.issues.slice(0, 3).map((i) => `${i.path.join(".") || "body"}: ${i.message}`);
  return `invalid request: ${first.join("; ")}`;
}
