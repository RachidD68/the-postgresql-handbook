-- Listing 17.24 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch17/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 17
BEGIN;
CREATE ROLE dana LOGIN;
GRANT support_agent TO dana;
GRANT CREATE ON SCHEMA lumina TO dana;
SET ROLE dana;
CREATE TABLE dana_scratch (id bigint PRIMARY KEY, note text);
RESET ROLE;

REASSIGN OWNED BY dana TO postgres;
DROP OWNED BY dana;
DROP ROLE dana;

SELECT tableowner FROM pg_tables WHERE tablename = 'dana_scratch';
ROLLBACK;
