-- Listing 12.30 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch12/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 12
SELECT full_name,
       round((full_name <-> 'Obrian')::numeric, 2) AS distance
FROM customer
ORDER BY full_name <-> 'Obrian', full_name
LIMIT 3;
