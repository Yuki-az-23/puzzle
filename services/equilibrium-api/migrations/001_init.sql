-- Equilibrium playtest schema, version 1.
-- Every statement is idempotent (IF NOT EXISTS), so running the file twice is
-- harmless; src/db.js also records it in schema_migrations and skips it later.

-- One row per landing-page sign-up. The token that lets its owner delete or
-- link it is never stored: only its SHA-256 (hex) is.
CREATE TABLE IF NOT EXISTS signups (
  id          uuid PRIMARY KEY,
  contact     text NOT NULL,
  contact_key text NOT NULL UNIQUE,          -- lower-cased, trimmed contact
  device      text NOT NULL,                 -- desktop | phone | both
  reader      boolean NOT NULL DEFAULT false, -- uses a screen reader
  motion      boolean NOT NULL DEFAULT false, -- prefers reduced motion
  colour      boolean NOT NULL DEFAULT false, -- colour-vision difference
  token_hash  text NOT NULL UNIQUE,
  tester_id   uuid,
  created_at  timestamptz NOT NULL DEFAULT now()
);

-- One row per game install (random id the game keeps in its settings).
CREATE TABLE IF NOT EXISTS testers (
  id                uuid PRIMARY KEY,
  first_seen        timestamptz NOT NULL DEFAULT now(),
  last_seen         timestamptz NOT NULL DEFAULT now(),
  platform          text,
  user_agent_family text,
  signup_id         uuid REFERENCES signups(id) ON DELETE SET NULL
);

-- One row per finished (or abandoned) level attempt.
CREATE TABLE IF NOT EXISTS attempts (
  id           uuid PRIMARY KEY,
  client_id    uuid NOT NULL UNIQUE,         -- idempotency key from the game
  tester_id    uuid NOT NULL REFERENCES testers(id) ON DELETE CASCADE,
  level        integer NOT NULL,
  attempt_no   integer NOT NULL,
  outcome      text NOT NULL,                -- win | overload | stasis | incomplete
  stars        integer NOT NULL,
  score        integer NOT NULL,
  turns_played integer NOT NULL,
  turns_total  integer NOT NULL,
  chaos        double precision,
  hints_used   integer NOT NULL,
  rewinds_used integer NOT NULL,
  lost_total   integer NOT NULL,
  time_total   double precision NOT NULL,    -- seconds
  time_plan    double precision NOT NULL,
  time_replay  double precision NOT NULL,
  finished_at  timestamptz NOT NULL,
  build        text NOT NULL,
  platform     text NOT NULL,
  detail       text NOT NULL,                -- anonymous | detailed
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS attempts_tester_idx ON attempts (tester_id);
CREATE INDEX IF NOT EXISTS attempts_level_idx ON attempts (level);

-- The replay detail: one row per wave of a "detailed" attempt.
CREATE TABLE IF NOT EXISTS attempt_turns (
  attempt_id  uuid NOT NULL REFERENCES attempts(id) ON DELETE CASCADE,
  wave        integer NOT NULL,
  layout      jsonb NOT NULL,
  losses      jsonb NOT NULL,
  collected   integer NOT NULL,
  lost        integer NOT NULL,
  chaos_after double precision,
  PRIMARY KEY (attempt_id, wave)
);
