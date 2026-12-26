-- Listing 17.17 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch17/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 17
SELECT c.relname AS table_name,
       has_any_column_privilege('lumina_app', c.oid, 'INSERT, UPDATE')
           OR has_table_privilege('lumina_app', c.oid, 'DELETE') AS can_write
FROM pg_class AS c
WHERE c.relnamespace = 'lumina'::regnamespace
  AND c.relkind IN ('r', 'p')
  AND NOT c.relrowsecurity
  AND has_any_column_privilege('lumina_app', c.oid, 'SELECT')
ORDER BY c.relname;
