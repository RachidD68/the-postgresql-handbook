-- Listing 15.17 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch15/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 15
EXPLAIN (COSTS OFF)
SELECT id FROM ticket WHERE reference LIKE 'LUM-4210%';

CREATE INDEX ticket_reference_pattern_idx
    ON ticket (reference text_pattern_ops);

EXPLAIN (COSTS OFF)
SELECT id FROM ticket WHERE reference LIKE 'LUM-4210%';

DROP INDEX ticket_reference_pattern_idx;
