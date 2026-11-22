-- Listing 16.48 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch16/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 16
BEGIN;
EXPLAIN (COSTS OFF) SELECT subject FROM ticket WHERE team_id = 3;

SET LOCAL random_page_cost = 4;
EXPLAIN (COSTS OFF) SELECT subject FROM ticket WHERE team_id = 3;
ROLLBACK;
