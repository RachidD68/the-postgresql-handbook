-- Listing 13.21 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch13/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 13
BEGIN;

CREATE FUNCTION fn_created_day(ts timestamptz)
RETURNS date
LANGUAGE sql
IMMUTABLE
AS $$ SELECT ts::date $$;

CREATE INDEX ticket_created_day_idx ON ticket (fn_created_day(created_at));

SET LOCAL timezone = 'Asia/Tokyo';
SET LOCAL enable_seqscan = off;

SELECT count(*) AS from_index
FROM ticket
WHERE fn_created_day(created_at) = '2026-01-14';

SELECT count(*) AS computed_now
FROM ticket
WHERE created_at::date = '2026-01-14';

ROLLBACK;
