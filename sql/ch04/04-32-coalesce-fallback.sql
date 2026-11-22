-- Listing 4.32 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch04/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 4
SELECT reference, priority,
       coalesce(assigned_agent_id::text, 'unassigned') AS agent
FROM ticket
WHERE status = 'open'
ORDER BY reference;
