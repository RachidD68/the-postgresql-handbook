-- Listing 13.32 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch13/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 13
BEGIN;

CREATE FUNCTION log_priority_changes()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO ticket_event (ticket_id, event_kind, payload, occurred_at)
    SELECT n.id, 'priority_changed',
           jsonb_build_object('from', o.priority, 'to', n.priority),
           now()
    FROM new_rows AS n
    JOIN old_rows AS o ON o.id = n.id
    WHERE o.priority IS DISTINCT FROM n.priority;
    RETURN NULL;
END;
$$;

CREATE TRIGGER ticket_audit_priority
    AFTER UPDATE ON ticket
    REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
    FOR EACH STATEMENT
    EXECUTE FUNCTION log_priority_changes();

UPDATE ticket SET priority = 'low' WHERE status = 'closed';

SELECT payload ->> 'from' AS was, count(*) AS events
FROM ticket_event
WHERE event_kind = 'priority_changed'
GROUP BY was
ORDER BY was;

ROLLBACK;
