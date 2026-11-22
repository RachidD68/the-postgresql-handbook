-- Listing 6.18 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
-- Intentionally fails with SQLSTATE 23503
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE agent_contract (
    agent_id     bigint NOT NULL REFERENCES agent (id),
    valid_during tstzrange NOT NULL,
    CONSTRAINT agent_contract_pk
        PRIMARY KEY (agent_id, valid_during WITHOUT OVERLAPS)
);
CREATE TABLE on_call_shift (
    agent_id bigint NOT NULL,
    during   tstzrange NOT NULL,
    CONSTRAINT on_call_shift_pk
        PRIMARY KEY (agent_id, during WITHOUT OVERLAPS),
    CONSTRAINT on_call_contract_fk
        FOREIGN KEY (agent_id, PERIOD during)
        REFERENCES agent_contract (agent_id, PERIOD valid_during)
);
INSERT INTO agent_contract (agent_id, valid_during)
VALUES (1, '[2025-01-01 00:00+00, 2026-01-01 00:00+00)'),
       (1, '[2026-01-01 00:00+00, 2026-02-01 00:00+00)');

-- New Year's Eve, straddling both contracts: covered, accepted.
INSERT INTO on_call_shift (agent_id, during)
VALUES (1, '[2025-12-31 20:00+00, 2026-01-01 04:00+00)');

-- Four hours past the end of the last contract: refused.
INSERT INTO on_call_shift (agent_id, during)
VALUES (1, '[2026-01-31 20:00+00, 2026-02-01 04:00+00)');

ROLLBACK;
