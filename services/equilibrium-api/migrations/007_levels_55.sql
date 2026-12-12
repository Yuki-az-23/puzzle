-- Equilibrium playtest schema, version 7: 55 levels (spec 15.40 as amended
-- 2026-12-12: the first rule has four levels, rules 2-4 five each). Idempotent
-- like 001.

-- The game grew from 48 levels to 55, so a count may name levels 1-55. A
-- database made before this has 006's check of 1-48 under the name
-- level_counts_level_check; 003 now writes 1-55 for a new database, and this
-- file puts the same check under the same name on both.
ALTER TABLE level_counts DROP CONSTRAINT IF EXISTS level_counts_level_check;
ALTER TABLE level_counts ADD CONSTRAINT level_counts_level_check CHECK (level BETWEEN 1 AND 55);
