-- Listing 18.8 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch18/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 18
SELECT count(*) FROM drill_ticket;

SELECT pg_promote();

SELECT pg_is_in_recovery(), pg_walfile_name(pg_current_wal_lsn());
