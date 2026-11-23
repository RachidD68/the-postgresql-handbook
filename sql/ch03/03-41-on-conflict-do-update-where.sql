-- Listing 3.41 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
INSERT INTO tag (name, description)
VALUES
    ('invoice', 'Invoice contents, delivery, and tax lines'),
    ('mobile',  'iOS and Android apps')
ON CONFLICT (name) DO UPDATE
SET description = EXCLUDED.description
WHERE tag.description <> EXCLUDED.description   -- <> means "is not equal to"
RETURNING id, name, description;
