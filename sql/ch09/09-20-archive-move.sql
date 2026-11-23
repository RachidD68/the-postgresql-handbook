-- Listing 9.20 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch09/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 9
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
CREATE TEMP TABLE ticket_event_archive (
    id bigint, ticket_id bigint, event_kind text,
    payload jsonb, occurred_at timestamptz
);

WITH moved AS (
    DELETE FROM ticket_event
    WHERE occurred_at < '2025-12-01 00:00:00+00'
    RETURNING id, ticket_id, event_kind, payload, occurred_at
)
INSERT INTO ticket_event_archive (id, ticket_id, event_kind, payload, occurred_at)
SELECT id, ticket_id, event_kind, payload, occurred_at
FROM moved;

SELECT (SELECT count(*) FROM ticket_event) AS live,
       (SELECT count(*) FROM ticket_event_archive) AS archived;
