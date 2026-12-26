-- Listing 8.12 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
-- Wrong: a ticket with two tags has its minutes added twice.
SELECT tm.name AS team,
       sum(t.resolution_minutes)           AS total_minutes,
       round(avg(t.resolution_minutes), 0) AS avg_minutes
FROM ticket AS t
JOIN team AS tm ON tm.id = t.team_id
JOIN ticket_tag AS tt ON tt.ticket_id = t.id
GROUP BY tm.id
ORDER BY tm.name;

-- Right: without the tag table, one row is one ticket again.
SELECT tm.name AS team,
       sum(t.resolution_minutes)           AS total_minutes,
       round(avg(t.resolution_minutes), 0) AS avg_minutes
FROM ticket AS t
JOIN team AS tm ON tm.id = t.team_id
GROUP BY tm.id
ORDER BY tm.name;
