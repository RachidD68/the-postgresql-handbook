-- Listing 6.15 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
-- Intentionally fails with SQLSTATE 23505
BEGIN;

CREATE TABLE sla_target (
    team_id          bigint REFERENCES team (id),  -- NULL = company-wide default
    priority         ticket_priority NOT NULL,
    response_minutes integer NOT NULL,
    CONSTRAINT sla_target_key UNIQUE (team_id, priority)
);
INSERT INTO sla_target (team_id, priority, response_minutes)
VALUES (NULL, 'urgent', 60),
       (NULL, 'urgent', 30);  -- two defaults for urgent, and UNIQUE lets both in

ALTER TABLE sla_target
    ADD CONSTRAINT sla_target_strict_key
        UNIQUE NULLS NOT DISTINCT (team_id, priority);

ROLLBACK;  -- undo the whole demo, scratch table included
