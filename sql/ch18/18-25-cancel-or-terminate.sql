-- Listing 18.25 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch18/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 18
SELECT pg_cancel_backend(441);     -- cancel its running statement

SELECT pg_terminate_backend(441);  -- close its connection
