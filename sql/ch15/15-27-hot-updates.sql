-- Listing 15.27 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch15/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 15
CREATE TABLE hot_packed AS SELECT id, updated_at FROM ticket;
CREATE TABLE hot_roomy WITH (fillfactor = 80) AS
    SELECT id, updated_at FROM ticket;
CREATE TABLE hot_indexed WITH (fillfactor = 80) AS
    SELECT id, updated_at FROM ticket;
CREATE INDEX hot_indexed_updated_idx ON hot_indexed (updated_at);

UPDATE hot_packed  SET updated_at = '2026-01-15 09:00:00+00' WHERE id % 10 = 0;
UPDATE hot_roomy   SET updated_at = '2026-01-15 09:00:00+00' WHERE id % 10 = 0;
UPDATE hot_indexed SET updated_at = '2026-01-15 09:00:00+00' WHERE id % 10 = 0;

SELECT pg_stat_force_next_flush();

SELECT relname, n_tup_upd, n_tup_hot_upd
FROM pg_stat_user_tables
WHERE relname LIKE 'hot_%'
ORDER BY relname;

DROP TABLE hot_packed, hot_roomy, hot_indexed;
