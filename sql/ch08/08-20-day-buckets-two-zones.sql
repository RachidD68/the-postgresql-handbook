-- Listing 8.20 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch08/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 8
SET timezone TO 'UTC';
SELECT date_trunc('day', created_at)::date AS filed_on,
       count(*) AS tickets
FROM ticket
WHERE created_at >= '2026-01-12 00:00:00+00'
GROUP BY filed_on
ORDER BY filed_on;

SET timezone TO 'Asia/Tokyo';
SELECT date_trunc('day', created_at)::date AS filed_on,
       count(*) AS tickets
FROM ticket
WHERE created_at >= '2026-01-12 00:00:00+00'
GROUP BY filed_on
ORDER BY filed_on;

RESET timezone;
