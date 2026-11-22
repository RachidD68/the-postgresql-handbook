-- Listing 5.27 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch05/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 5
-- Intentionally fails with SQLSTATE 23514
BEGIN;

CREATE DOMAIN satisfaction_score AS smallint
    CHECK (VALUE BETWEEN 1 AND 5);

CREATE TABLE scratch_survey (
    ticket_reference text NOT NULL,
    support_score    satisfaction_score,
    product_score    satisfaction_score
);

-- The rule travels with the type: a 7 is refused in either column.
INSERT INTO scratch_survey (ticket_reference, support_score, product_score)
VALUES ('LUM-1003', 5, 7);

ROLLBACK;
