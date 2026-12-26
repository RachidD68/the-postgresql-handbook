-- Listing 19.7 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch19/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 19
BEGIN;

-- 1. The empty parent, with its key and foreign key. Commits on its own.
CREATE TABLE event_history
    (LIKE ticket_event_flat INCLUDING DEFAULTS INCLUDING IDENTITY,
     PRIMARY KEY (id, occurred_at),
     FOREIGN KEY (ticket_id) REFERENCES ticket (id) ON DELETE CASCADE)
    PARTITION BY RANGE (occurred_at);

-- 2. The index that key needs on the live table. In production add
--    CONCURRENTLY, which must run outside any transaction block.
CREATE UNIQUE INDEX event_flat_key ON ticket_event_flat (id, occurred_at);

-- 3. The bound, proved ahead of time. Each statement commits on its own.
ALTER TABLE ticket_event_flat ADD CONSTRAINT event_flat_range
    CHECK (occurred_at >= '2025-07-01 00:00:00+00'
       AND occurred_at <  '2026-03-01 00:00:00+00') NOT VALID;
SET client_min_messages = debug1;
ALTER TABLE ticket_event_flat VALIDATE CONSTRAINT event_flat_range;

-- 4. The switch. In production BEGIN goes here: one short transaction.
SET LOCAL lock_timeout = '400ms';
LOCK TABLE ticket, ticket_event_flat IN ACCESS EXCLUSIVE MODE;
ALTER TABLE ticket_event_flat DROP CONSTRAINT ticket_event_pkey;
ALTER TABLE ticket_event_flat
    ADD CONSTRAINT event_flat_key PRIMARY KEY USING INDEX event_flat_key;
ALTER TABLE ticket_event_flat ALTER COLUMN id DROP IDENTITY;
ALTER TABLE event_history ATTACH PARTITION ticket_event_flat
    FOR VALUES FROM ('2025-07-01 00:00:00+00') TO ('2026-03-01 00:00:00+00');
RESET client_min_messages;
SELECT setval(pg_get_serial_sequence('event_history', 'id'),
              (SELECT max(id) FROM ticket_event_flat));
CREATE TABLE event_history_2026_03 PARTITION OF event_history
    FOR VALUES FROM ('2026-03-01 00:00:00+00') TO ('2026-04-01 00:00:00+00');
-- In production the two renames of Listing 19.3 go here, then COMMIT.

ROLLBACK;
