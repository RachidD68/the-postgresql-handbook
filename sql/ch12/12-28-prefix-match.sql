-- Listing 12.28 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch12/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 12
SELECT reference, subject
FROM ticket
WHERE search_tsv @@ to_tsquery('english', 'exp:*')
ORDER BY reference;
