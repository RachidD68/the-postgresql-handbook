-- Listing 8.32 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
SELECT tm.name AS team,
       mode() WITHIN GROUP (ORDER BY t.priority) AS usual_priority,
       mode() WITHIN GROUP (ORDER BY t.channel)  AS usual_channel
FROM ticket AS t
JOIN team AS tm ON tm.id = t.team_id
GROUP BY tm.id
ORDER BY tm.name;
