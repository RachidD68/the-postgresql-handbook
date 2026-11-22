-- Listing 6.17 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
-- Intentionally fails with SQLSTATE 23P01
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE on_call_shift (
    agent_id bigint NOT NULL REFERENCES agent (id),
    during   tstzrange NOT NULL,
    CONSTRAINT on_call_no_overlap
        EXCLUDE USING gist (agent_id WITH =, during WITH &&)
);
INSERT INTO on_call_shift (agent_id, during)
VALUES (1, '[2026-01-15 09:00+00, 2026-01-15 17:00+00)'),
       (1, '[2026-01-15 17:00+00, 2026-01-16 01:00+00)'),  -- back to back: fine
       (2, '[2026-01-15 12:00+00, 2026-01-15 20:00+00)');  -- another agent: fine

INSERT INTO on_call_shift (agent_id, during)
VALUES (1, '[2026-01-15 16:00+00, 2026-01-15 18:00+00)');  -- Priya, twice at 16:00

ROLLBACK;
