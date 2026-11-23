-- Solution to Exercise 9.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 9
--              (a fresh reset: all 121 events must be in ticket_event)

-- Rolled back at the end, so the log is intact for the next exercise.
BEGIN;

CREATE TEMP TABLE ticket_event_archive (
    id bigint, ticket_id bigint, event_kind text,
    payload jsonb, occurred_at timestamptz
);

-- Two writing steps and a reading one. RETURNING is the only channel
-- between them: archived reads moved, the main SELECT reads archived.
WITH moved AS (
    DELETE FROM ticket_event
    WHERE ticket_id IN (SELECT id FROM ticket WHERE status = 'closed')
    RETURNING id, ticket_id, event_kind, payload, occurred_at
),
archived AS (
    INSERT INTO ticket_event_archive (id, ticket_id, event_kind, payload, occurred_at)
    SELECT id, ticket_id, event_kind, payload, occurred_at
    FROM moved
    RETURNING event_kind
)
SELECT event_kind, count(*) AS events_moved
FROM archived
GROUP BY event_kind
ORDER BY events_moved DESC, event_kind;
--  status_changed 34, assigned 17, created 17: the 68 events of the 17
--  closed tickets.

-- The next statement sees what the move did:
SELECT (SELECT count(*) FROM ticket_event) AS live,
       (SELECT count(*) FROM ticket_event_archive) AS in_archive;
--  live 53, in_archive 68 (the log held 121).

ROLLBACK;

-- The prediction: written FROM ticket_event_archive, the receipt is empty,
-- although the move still happens. Every part of one statement works from
-- the snapshot taken when it began, and in that picture the archive holds
-- nothing yet. The INSERT's RETURNING is the only way the main query can
-- see the rows.
