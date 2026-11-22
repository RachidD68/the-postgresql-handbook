-- Listing 6.38 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
BEGIN;
CREATE TEMP TABLE before_alter AS
    SELECT pg_relation_filenode('ticket') AS node;

ALTER TABLE ticket ADD COLUMN region text NOT NULL DEFAULT 'emea';
SELECT pg_relation_filenode('ticket') = node AS same_file FROM before_alter;

ALTER TABLE ticket
    ADD COLUMN subject_chars integer
        GENERATED ALWAYS AS (length(subject)) VIRTUAL;
SELECT pg_relation_filenode('ticket') = node AS same_file FROM before_alter;

ALTER TABLE ticket
    ADD COLUMN subject_length integer
        GENERATED ALWAYS AS (length(subject)) STORED;
SELECT pg_relation_filenode('ticket') = node AS same_file FROM before_alter;
ROLLBACK;
