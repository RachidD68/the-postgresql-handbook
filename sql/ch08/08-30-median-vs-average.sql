-- Listing 8.30 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
SELECT tm.name AS team,
       count(t.resolution_minutes) AS resolved,
       round(avg(t.resolution_minutes), 0) AS avg_minutes,
       percentile_cont(0.5) WITHIN GROUP
           (ORDER BY t.resolution_minutes) AS median_cont,
       percentile_disc(0.5) WITHIN GROUP
           (ORDER BY t.resolution_minutes) AS median_disc
FROM ticket AS t
JOIN team AS tm ON tm.id = t.team_id
GROUP BY tm.id
ORDER BY tm.name;
