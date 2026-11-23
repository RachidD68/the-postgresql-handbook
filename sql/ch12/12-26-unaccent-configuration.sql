-- Listing 12.26 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch12/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 12
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
CREATE EXTENSION IF NOT EXISTS unaccent;

CREATE TEXT SEARCH CONFIGURATION lumina_english (COPY = english);
ALTER TEXT SEARCH CONFIGURATION lumina_english
    ALTER MAPPING FOR hword, hword_part, word
    WITH unaccent, english_stem;

SELECT to_tsvector('english',        'Résumé exports crashed in Zürich') AS plain,
       to_tsvector('lumina_english', 'Résumé exports crashed in Zürich') AS tuned;
