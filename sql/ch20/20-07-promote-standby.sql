-- Listing 20.7 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch20/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 20
SELECT pg_promote();

SELECT pg_is_in_recovery(), pg_walfile_name(pg_current_wal_lsn());
