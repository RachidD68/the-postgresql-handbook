-- Listing 9.22 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch09/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 9
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
WITH moved AS (
    DELETE FROM ticket_event
    WHERE occurred_at < '2025-12-01 00:00:00+00'
    RETURNING id
)
SELECT (SELECT count(*) FROM moved) AS deleted,
       (SELECT count(*) FROM ticket_event) AS still_visible;

SELECT count(*) AS afterwards FROM ticket_event;
