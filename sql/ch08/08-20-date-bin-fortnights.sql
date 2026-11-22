-- Listing 8.20 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
SELECT date_bin('14 days', created_at,
                timestamptz '2025-11-03 00:00:00+00')::date AS fortnight_of,
       count(*) AS tickets_filed
FROM ticket
GROUP BY fortnight_of
ORDER BY fortnight_of;
