-- Listing 19.7 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch19/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 19
BEGIN;

CREATE TABLE event_history
    (LIKE ticket_event_flat INCLUDING DEFAULTS INCLUDING IDENTITY)
    PARTITION BY RANGE (occurred_at);
ALTER TABLE ticket_event_flat ALTER COLUMN id DROP IDENTITY;

ALTER TABLE ticket_event_flat ADD CONSTRAINT event_flat_range
    CHECK (occurred_at >= '2025-07-01 00:00:00+00'
       AND occurred_at <  '2026-03-01 00:00:00+00') NOT VALID;

SET client_min_messages = debug1;
ALTER TABLE ticket_event_flat VALIDATE CONSTRAINT event_flat_range;
ALTER TABLE event_history ATTACH PARTITION ticket_event_flat
    FOR VALUES FROM ('2025-07-01 00:00:00+00') TO ('2026-03-01 00:00:00+00');

ROLLBACK;
