-- Listing 10.21 — The PostgreSQL Handbook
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
           rank() OVER (PARTITION BY month_of
                        ORDER BY resolved DESC) AS place
    FROM agent_months
)
SELECT month_of, full_name, resolved
FROM placed
WHERE place = 1
ORDER BY month_of, full_name;
