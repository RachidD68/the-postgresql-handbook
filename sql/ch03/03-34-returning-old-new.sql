-- Listing 3.34 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
UPDATE ticket
SET priority = 'urgent'
WHERE reference = 'LUM-1039'
RETURNING reference, old.priority AS was, new.priority AS now;
