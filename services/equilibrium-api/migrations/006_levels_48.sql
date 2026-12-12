-- Equilibrium playtest schema, version 6: 48 levels (spec 15.40, practice
-- levels). Idempotent like 001.

-- The game grew from 25 levels to 48, so a count may name levels 1-48. A
-- database made before this has 003's check of 1-25, which Postgres named
-- level_counts_level_check; 003 now writes 1-48 for a new database, and this
-- file puts the same check under the same name on both.
ALTER TABLE level_counts DROP CONSTRAINT IF EXISTS level_counts_level_check;
ALTER TABLE level_counts ADD CONSTRAINT level_counts_level_check CHECK (level BETWEEN 1 AND 48);
