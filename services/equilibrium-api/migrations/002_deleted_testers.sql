-- Equilibrium playtest schema, version 2: "Delete my play data" stays deleted.
-- Idempotent like 001.

-- One row per tester id that asked for its play data to be deleted. Only the
-- SHA-256 (hex) of the id is kept, never the id itself. A batch or a link that
-- arrives later for that id (a queued retry still in flight) is dropped instead
-- of creating the tester again.
CREATE TABLE IF NOT EXISTS deleted_testers (
  tester_hash text PRIMARY KEY,
  deleted_at  timestamptz NOT NULL DEFAULT now()
);
