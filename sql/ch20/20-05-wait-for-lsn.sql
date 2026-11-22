-- Listing 20.5 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch20/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 20
-- on the primary, right after the write commits
SELECT pg_current_wal_insert_lsn();

-- on the standby, before the read, with the value that came back
WAIT FOR LSN '0/1B0114A0' WITH (TIMEOUT '2s');
