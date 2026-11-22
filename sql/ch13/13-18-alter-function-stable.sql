-- Listing 13.18 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch13/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 13
ALTER FUNCTION fn_ticket_age(bigint, timestamptz) STABLE;

SELECT proname, provolatile
FROM pg_proc
WHERE proname IN ('fn_ticket_age', 'fn_resolution_summary')
ORDER BY proname;
