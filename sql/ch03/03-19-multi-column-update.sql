-- Listing 3.19 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
UPDATE ticket
SET assigned_agent_id = 1,
    first_response_at = '2026-01-15 09:12:00+00'
WHERE reference = 'LUM-1036';

SELECT reference, status, assigned_agent_id, first_response_at
FROM ticket
WHERE reference = 'LUM-1036';
