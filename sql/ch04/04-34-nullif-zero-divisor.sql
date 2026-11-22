-- Listing 4.34 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch04/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 4
SELECT count(*) AS open_tickets,
       count(*) - count(assigned_agent_id) AS unassigned,
       round(100.0 * (count(*) - count(assigned_agent_id))
             / nullif(count(*), 0), 1) AS pct_unassigned
FROM ticket
WHERE team_id = 3 AND status = 'open';
