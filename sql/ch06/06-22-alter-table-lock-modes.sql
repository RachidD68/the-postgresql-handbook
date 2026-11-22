-- Listing 6.22 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
BEGIN;
ALTER TABLE ticket
    ADD CONSTRAINT ticket_body_length_check
        CHECK (length(body) <= 10000) NOT VALID;
SELECT mode FROM pg_locks
WHERE relation = 'ticket'::regclass AND pid = pg_backend_pid()
ORDER BY mode;
ROLLBACK;

BEGIN;
ALTER TABLE ticket VALIDATE CONSTRAINT ticket_subject_length_check;
SELECT mode FROM pg_locks
WHERE relation = 'ticket'::regclass AND pid = pg_backend_pid()
ORDER BY mode;
ROLLBACK;
