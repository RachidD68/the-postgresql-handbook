-- Listing 3.23 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
BEGIN;

UPDATE ticket
SET status = 'closed';

-- UPDATE 40 is not what you meant. Nothing is permanent yet, so take it back:
ROLLBACK;

SELECT reference, status
FROM ticket
WHERE reference = 'LUM-1036';
