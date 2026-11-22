-- Listing 5.8 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch05/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 5
SELECT 'apple' < 'Banana'             AS default_rules,
       'apple' < 'Banana' COLLATE "C" AS byte_order;
