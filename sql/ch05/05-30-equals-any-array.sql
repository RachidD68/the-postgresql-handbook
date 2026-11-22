-- Listing 5.30 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch05/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 5
SELECT count(*) AS still_with_us
FROM ticket
WHERE status = ANY (ARRAY['open', 'waiting_on_customer']);
