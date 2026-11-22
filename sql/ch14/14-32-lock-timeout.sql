-- Listing 14.32 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch14/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 14
-- [A]
BEGIN;
SELECT count(*) AS open_tickets FROM ticket WHERE status = 'open';

-- [B] expect-error 55P03
BEGIN;
SET LOCAL lock_timeout = '500ms';
ALTER TABLE ticket ADD COLUMN escalated_at timestamptz;

-- [B]
ROLLBACK;

-- [A]
COMMIT;
