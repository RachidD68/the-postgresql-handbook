-- Solution to Exercise 19.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 19
-- Setup:       sql/ch19/19-01-partitioned-parent.sql
-- Setup:       sql/ch19/19-02-monthly-partitions.sql
-- Setup:       sql/ch19/19-03-copy-and-swap.sql
-- Setup:       sql/ch19/19-15-delete-vs-detach.sql
--              (the chapter's own partitioning work; 19-15 creates the
--              2026_03 partition)

BEGIN;

INSERT INTO ticket_event (ticket_id, event_kind, payload, occurred_at)
VALUES (1, 'routing_demo', '{}', '2026-03-15 12:00:00+00'),
       (1, 'routing_demo', '{}', '2027-01-01 00:00:00+00');

SELECT tableoid::regclass AS landed_in, occurred_at
FROM ticket_event
WHERE event_kind = 'routing_demo'
ORDER BY occurred_at;
--        landed_in       |      occurred_at
--  ticket_event_2026_03  | 2026-03-15 12:00:00+00
--  ticket_event_default  | 2027-01-01 00:00:00+00

ROLLBACK;

-- The March row routed to its month. The 2027 row was ROUTED, not
-- rejected: it is now a squatter in DEFAULT. Left committed, it would make
-- CREATE TABLE ... PARTITION OF for January 2027 fail with
--   ERROR:  updated partition constraint for default partition
--           "ticket_event_default" would be violated by some row
-- until someone moved it out. The conveyor discipline failed silently, which is
-- exactly what the chapter's DEFAULT-count health check exists to page you
-- about.
