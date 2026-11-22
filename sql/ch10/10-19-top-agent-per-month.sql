-- Listing 10.19 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch10/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 10
WITH agent_months AS (
    SELECT date_trunc('month', t.resolved_at)::date AS month_of,
           a.id, a.full_name, count(*) AS resolved
    FROM ticket AS t
    JOIN agent AS a ON a.id = t.assigned_agent_id
    WHERE t.resolved_at IS NOT NULL
    GROUP BY month_of, a.id
),
placed AS (
    SELECT month_of, full_name, resolved,
           row_number() OVER w                  AS place,
           resolved - lead(resolved) OVER w     AS ahead_by
    FROM agent_months
    WINDOW w AS (PARTITION BY month_of ORDER BY resolved DESC, id)
)
SELECT month_of, full_name, resolved, ahead_by
FROM placed
WHERE place = 1
ORDER BY month_of;
