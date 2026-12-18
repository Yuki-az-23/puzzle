-- Equilibrium playtest schema, version 8: 64 levels (first world: nine new
-- boards, 2-10, after level 1; every old level from 2 on moved up by 9).
-- Idempotent like 001.

-- The game grew from 55 levels to 64, so a count may name levels 1-64. A
-- database made before this has 007's check of 1-55 under the name
-- level_counts_level_check; 003 now writes 1-64 for a new database, and this
-- file puts the same check under the same name on both.
ALTER TABLE level_counts DROP CONSTRAINT IF EXISTS level_counts_level_check;
ALTER TABLE level_counts ADD CONSTRAINT level_counts_level_check CHECK (level BETWEEN 1 AND 64);
