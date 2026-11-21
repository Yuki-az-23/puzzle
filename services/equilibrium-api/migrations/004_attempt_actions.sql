-- Equilibrium playtest schema, version 4: the path of an attempt (spec 15.28).
-- Idempotent like 001.

-- One row per "detailed" attempt that sent any of the action keys: every board
-- action as a timed event, the interface context when the attempt ended, the
-- per-wave times, and how many events were dropped per kind. Each column is
-- NULL when the game left that key out (an empty log sends no events).
-- No free text reaches these columns: src/schemas.js takes fixed codes,
-- bounded numbers and booleans only.
CREATE TABLE IF NOT EXISTS attempt_actions (
  attempt_id uuid PRIMARY KEY REFERENCES attempts(id) ON DELETE CASCADE,
  events     jsonb,
  context    jsonb,
  waves      jsonb,
  dropped    jsonb
);

-- True when this win was the tester's first win of the level; false for any
-- other attempt of a build that sends the key; NULL when it was not sent
-- (an older build, or an anonymous report).
ALTER TABLE attempts ADD COLUMN IF NOT EXISTS first_win boolean;
