-- Listing 16.23 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch16/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 16
EXPLAIN (ANALYZE, BUFFERS OFF, COSTS OFF, TIMING OFF, SUMMARY OFF)
SELECT t.id, e.id
FROM ticket AS t
JOIN ticket_event AS e ON e.ticket_id = t.id
ORDER BY t.id
LIMIT 10;
