-- Listing 5.10 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch05/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 5
CREATE COLLATION case_insensitive (
    provider = icu, locale = 'und-u-ks-level2', deterministic = false
);

SELECT 'Fiona@Harbor.example' = 'fiona@harbor.example' AS plain_text,
       'Fiona@Harbor.example' = 'fiona@harbor.example' COLLATE case_insensitive
           AS with_collation,
       'Fiona@Harbor.example'::citext = 'fiona@harbor.example' AS with_citext;
