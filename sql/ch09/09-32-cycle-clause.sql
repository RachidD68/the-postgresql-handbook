-- Listing 9.32 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch09/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 9
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
CREATE TEMP TABLE imported_org (id int, manager_id int, full_name text);
INSERT INTO imported_org (id, manager_id, full_name)
VALUES (1, 3, 'Ana'), (2, 1, 'Ben'), (3, 2, 'Chidi');

WITH RECURSIVE chain AS (
    SELECT id, manager_id, full_name, 1 AS level
    FROM imported_org
    WHERE id = 2
  UNION ALL
    SELECT o.id, o.manager_id, o.full_name, chain.level + 1
    FROM imported_org AS o
    JOIN chain ON o.id = chain.manager_id
) CYCLE id SET is_cycle USING path
SELECT level, full_name, is_cycle, path
FROM chain
ORDER BY path;
