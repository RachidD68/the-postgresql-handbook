-- Listing 15.35 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch15/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 15
SELECT indexrelid::regclass AS invalid_index
FROM pg_index
WHERE NOT indisvalid;

DROP INDEX CONCURRENTLY ticket_one_open_uq;

REINDEX INDEX CONCURRENTLY ticket_customer_idx;
