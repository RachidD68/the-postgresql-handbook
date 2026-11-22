-- Listing 16.21 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch16/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 16
-- First, the join on its own: eager aggregation off for one transaction
BEGIN;
SET LOCAL enable_eager_aggregate = off;
EXPLAIN (ANALYZE, BUFFERS OFF, COSTS OFF, TIMING OFF, SUMMARY OFF)
SELECT c.company_name, count(*)
FROM ticket AS t
JOIN customer AS c ON c.id = t.customer_id
GROUP BY c.id, c.company_name;
ROLLBACK;

-- Then the same query as PostgreSQL 19 plans it by default
EXPLAIN (COSTS OFF)
SELECT c.company_name, count(*)
FROM ticket AS t
JOIN customer AS c ON c.id = t.customer_id
GROUP BY c.id, c.company_name;
