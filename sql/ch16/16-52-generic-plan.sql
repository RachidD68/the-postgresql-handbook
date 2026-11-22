-- Listing 16.52 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch16/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 16
PREPARE tickets_by_status (text) AS
SELECT subject FROM ticket WHERE status = $1;

EXPLAIN (COSTS OFF) EXECUTE tickets_by_status('open');

BEGIN;
SET LOCAL plan_cache_mode = force_generic_plan;
EXPLAIN (COSTS OFF) EXECUTE tickets_by_status('open');
ROLLBACK;

DEALLOCATE tickets_by_status;

EXPLAIN (GENERIC_PLAN, COSTS OFF)
SELECT subject FROM ticket WHERE status = $1;
