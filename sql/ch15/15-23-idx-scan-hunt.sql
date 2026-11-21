-- Listing 15.23 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch15/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 15
SELECT s.indexrelname AS never_scanned
FROM pg_stat_user_indexes AS s
JOIN pg_index AS i ON i.indexrelid = s.indexrelid
WHERE s.schemaname = 'lumina' AND s.relname = 'ticket'
  AND s.idx_scan = 0
  AND NOT i.indisunique AND NOT i.indisexclusion
ORDER BY s.indexrelname;
