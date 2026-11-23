-- Listing 5.4 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch05/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 5
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
-- The cent leaves at the moment of division, not at display time:
SELECT 100::money / 3     AS each_cut,
       100.00::numeric / 3 AS each_honest;
