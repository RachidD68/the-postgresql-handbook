-- Listing 20.15 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch20/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 20
CREATE PUBLICATION lumina_seq FOR ALL SEQUENCES;

-- on the subscriber, as the last step before a cutover:
ALTER SUBSCRIPTION lumina_sub REFRESH SEQUENCES;
