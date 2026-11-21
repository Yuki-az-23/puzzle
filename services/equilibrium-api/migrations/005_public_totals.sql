-- Equilibrium playtest schema, version 5: the public totals (spec 15.28, 4.6).
-- Idempotent like 001.

-- What is left of a month of play once it is summed: counts and sums only.
-- One row per month, level, build, language, input kind and screen form, and
-- only for a key that at least 5 testers played in that month (a smaller one
-- is folded into "other", or left out; see src/retention.js). `n` holds the
-- counters of src/measures.js countersOf(), added up, and pulses_to_first_win.
-- No tester id, no attempt id, no time finer than the month. These rows are
-- published as they are (GET /public/totals.json and .csv) and never deleted.
CREATE TABLE IF NOT EXISTS public_totals (
  month text NOT NULL,                       -- YYYY-MM (UTC month of attempts.created_at)
  level integer NOT NULL,
  build text NOT NULL,
  lang  text NOT NULL,                       -- a language code | unknown | other
  via   text NOT NULL,                       -- touch | mouse | key | unknown | other
  form  text NOT NULL,                       -- portrait | landscape | unknown | other
  n     jsonb NOT NULL,
  PRIMARY KEY (month, level, build, lang, via, form)
);

-- The months that were summed. A month is summed once, so its rows are
-- inserted and never merged; an attempt is deleted by age only when its month
-- is listed here.
CREATE TABLE IF NOT EXISTS totals_months (
  month     text PRIMARY KEY,                -- YYYY-MM
  summed_at timestamptz NOT NULL DEFAULT now()
);
