// Request body schemas (zod). They follow the shared contract between the
// landing page, the game and this service; unknown keys are dropped.

import { z } from "zod";

// Any 8-4-4-4-12 hex id. Postgres's uuid type accepts all of them, and the game
// makes its own ids, so the version and variant bits are not checked.
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const uuid = z.string().regex(UUID_RE, "must be a uuid");

const int = (min, max) => z.number().int().min(min).max(max);
const seconds = z.number().finite().min(0).max(1e7);
const chaos = z.number().finite().min(-1e6).max(1e6).nullable();
const cell = z.tuple([int(-1000, 1000), int(-1000, 1000)]);

// ISO 8601 date-time, with or without an offset (Godot's own date strings have
// none; those are read as UTC).
const isoDateTime = z
  .string()
  .max(40)
  .regex(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:?\d{2})?$/, "must be an ISO date-time")
  .refine((s) => !Number.isNaN(Date.parse(withZone(s))), "must be a valid date-time");

export function withZone(s) {
  return /(Z|[+-]\d{2}:?\d{2})$/.test(s) ? s : `${s}Z`;
}

export const signupBody = z.object({
  contact: z.string().trim().min(1).max(120),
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

const placement = z.object({
  type: z.enum(["adder", "subtractor", "multiplier", "divider"]),
  cell,
  dir: int(-360, 360).optional(),
  extra: z.record(z.string(), z.unknown()).optional(),
});

const loss = z.object({
  reason: z.string().min(1).max(60),
  cell: cell.nullable(),
  count: int(0, 100000),
});

const turn = z.object({
  wave: int(0, 1000),
  layout: z.array(placement).max(200),
  collected: int(0, 1000000),
  lost: int(0, 1000000),
  chaos_after: chaos,
  losses: z.array(loss).max(200),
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
  turns: z.array(turn).max(100).optional(),
});

export const attemptBatchBody = z.object({
  tester_id: uuid,
  build: z.string().min(1).max(40),
  platform: z.literal("web"),
  detail: z.enum(["anonymous", "detailed"]),
  attempts: z.array(attempt).min(1).max(20),
});

/** A short, human-readable summary of a zod error for the {error} body. */
export function describeError(error) {
  const first = error.issues.slice(0, 3).map((i) => `${i.path.join(".") || "body"}: ${i.message}`);
  return `invalid request: ${first.join("; ")}`;
}
