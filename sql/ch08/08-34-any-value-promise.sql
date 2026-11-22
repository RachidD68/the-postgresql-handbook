-- Listing 8.34 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
SELECT t.priority,
       any_value(s.first_response_minutes) AS promised,
       count(*) AS tickets
FROM ticket AS t
JOIN sla_policy AS s ON s.applies_to_priority = t.priority::text
GROUP BY t.priority
ORDER BY t.priority DESC;
