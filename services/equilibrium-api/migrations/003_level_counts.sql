-- Equilibrium playtest schema, version 3: anonymous level counts.
-- Idempotent like 001.

-- One row per day, build and kind of finished level, with a running total. A
-- player who shares no results still sends one count per finished level. No
-- tester id, no address and no time of day is stored: the row says only how
-- many times this happened on this day.
CREATE TABLE IF NOT EXISTS level_counts (
  day       date    NOT NULL,
  build     text    NOT NULL,
  level     int     NOT NULL CHECK (level BETWEEN 1 AND 64),  -- 25 before 006, 48 before 007, 55 before 008 (spec 15.40)
  outcome   text    NOT NULL,
  stars     int     NOT NULL CHECK (stars BETWEEN 0 AND 3),
  first_win boolean NOT NULL,
  n         integer NOT NULL DEFAULT 1,
  PRIMARY KEY (day, build, level, outcome, stars, first_win)
);
