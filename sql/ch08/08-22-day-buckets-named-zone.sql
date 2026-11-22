-- Listing 8.22 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
SELECT (date_trunc('day', created_at, 'Asia/Tokyo')
           AT TIME ZONE 'Asia/Tokyo')::date AS tokyo_day,
       count(*) AS tickets
FROM ticket
WHERE created_at >= '2026-01-12 00:00:00+00'
GROUP BY tokyo_day
ORDER BY tokyo_day;
